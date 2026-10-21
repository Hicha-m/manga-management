using System.Diagnostics;
using System.Security.Cryptography;
using MangaManagement.Contracts;
using MangaManagement.Persistence;
using Microsoft.AspNetCore.Identity;
using Npgsql;

namespace MangaManagement.Identity;

public sealed class AccountEmailService(Database database, AccountEmailQueue mailbox, EmailCodeProtection codes)
{
    public const string ConfirmPurpose = "CONFIRM_EMAIL";
    public const string ResetPurpose = "RESET_PASSWORD";
    private readonly PasswordHasher<object> hasher = new();
    private readonly object hashContext = new();
    private static ApiFailure InvalidProof() => new(400, "INVALID_EMAIL_PROOF", "Code invalide, expiré ou déjà utilisé.");

    internal static async Task LockAddress(NpgsqlConnection connection, string email, CancellationToken ct)
    {
        await using var guard = Database.Command(connection, "SELECT pg_advisory_xact_lock(hashtextextended(@email,1))", ("email", email.ToUpperInvariant()));
        await guard.ExecuteNonQueryAsync(ct);
    }

    public async Task Request(string? address, string purpose, CancellationToken ct)
    {
        var email = IdentityService.Email(address);
        mailbox.EnsureEnabled();
        var watch = Stopwatch.StartNew();
        try
        {
            await using var connection = await database.Open(ct);
            await using var transaction = await connection.BeginTransactionAsync(ct);
            await LockAddress(connection, email, ct);
            await RequestInsideTransaction(connection, email, purpose, ct);
            await transaction.CommitAsync(ct);
        }
        finally
        {
            // A response floor reduces the obvious eligible/ineligible timing difference;
            // it is not a claim of constant timing under load or a substitute for rate limits.
            var remaining = TimeSpan.FromMilliseconds(300) - watch.Elapsed;
            if (remaining > TimeSpan.Zero) await Task.Delay(remaining, ct);
        }
    }

    internal async Task RequestInsideTransaction(NpgsqlConnection connection, string email, string purpose, CancellationToken ct)
    {
        mailbox.EnsureEnabled();
        if (purpose is not (ConfirmPurpose or ResetPurpose)) throw new InvalidOperationException("Unknown email purpose.");
        await using (var cleanup = Database.Command(connection, """
            DELETE FROM account_email_request WHERE (email_hash,purpose) IN
              (SELECT email_hash,purpose FROM account_email_request WHERE window_started_at<now()-interval '2 hours' LIMIT 100);
            DELETE FROM account_email_token WHERE token_hash IN
              (SELECT token_hash FROM account_email_token WHERE expires_at<now() ORDER BY expires_at LIMIT 100);
            """))
            await cleanup.ExecuteNonQueryAsync(ct);
        // Same gate for existing and unknown addresses: no account existence in the response.
        await using (var rate = Database.Command(connection, """
            INSERT INTO account_email_request(email_hash,purpose) VALUES(@email,@purpose)
            ON CONFLICT(email_hash,purpose) DO UPDATE SET
              window_started_at=CASE WHEN account_email_request.window_started_at<=now()-interval '1 hour' THEN now() ELSE account_email_request.window_started_at END,
              issued_count=CASE WHEN account_email_request.window_started_at<=now()-interval '1 hour' THEN 1 ELSE account_email_request.issued_count+1 END,
              last_issued_at=now()
            WHERE account_email_request.last_issued_at<=now()-interval '1 minute'
              AND (account_email_request.window_started_at<=now()-interval '1 hour' OR account_email_request.issued_count<5)
            RETURNING issued_count
            """, ("email", IdentityService.Hash(email.ToUpperInvariant())), ("purpose", purpose)))
            if (await rate.ExecuteScalarAsync(ct) is null) return;

        Guid user;
        long version;
        bool verified, hasPassword;
        string recipient;
        await using (var lookup = Database.Command(connection,
            "SELECT id,email,email_verified,password_hash IS NOT NULL,credential_version FROM app_user WHERE normalized_email=@email FOR UPDATE", ("email", email.ToUpperInvariant())))
        await using (var reader = await lookup.ExecuteReaderAsync(ct))
        {
            if (!await reader.ReadAsync(ct)) return;
            user = reader.GetGuid(0); recipient = reader.GetString(1); verified = reader.GetBoolean(2); hasPassword = reader.GetBoolean(3); version = reader.GetInt64(4);
        }
        // Recovery cannot silently add a password to a Google-only identity or verify a pending signup.
        if (!hasPassword || (purpose == ConfirmPurpose ? verified : !verified)) return;
        var code = RandomNumberGenerator.GetInt32(1_000_000).ToString("D6", System.Globalization.CultureInfo.InvariantCulture);
        // Avoid reusing any still-unexpired digits for this account/action, even
        // after invalidation: an old message must not become the newest proof.
        var previous = new List<(string Id, string Hash)>();
        await using (var existing = Database.Command(connection, """
            SELECT token_hash,protected_code_hash FROM account_email_token
            WHERE user_id=@user AND purpose=@purpose AND expires_at>now() AND protected_code_hash IS NOT NULL
            """, ("user", user), ("purpose", purpose)))
        await using (var reader = await existing.ExecuteReaderAsync(ct))
            while (await reader.ReadAsync(ct)) previous.Add((reader.GetString(0), reader.GetString(1)));
        while (previous.Any(proof => codes.Matches(proof.Id, proof.Hash, code)))
            code = RandomNumberGenerator.GetInt32(1_000_000).ToString("D6", System.Globalization.CultureInfo.InvariantCulture);
        var proofId = IdentityService.Hash(IdentityService.Secret());
        var expires = DateTimeOffset.UtcNow.AddMinutes(10);
        await using (var invalidate = Database.Command(connection,
            "UPDATE account_email_token SET consumed_at=now() WHERE user_id=@user AND purpose=@purpose AND consumed_at IS NULL", ("user", user), ("purpose", purpose)))
            await invalidate.ExecuteNonQueryAsync(ct);
        await using (var insert = Database.Command(connection, """
            INSERT INTO account_email_token(token_hash,user_id,purpose,credential_version,expires_at,protected_code_hash)
            VALUES(@hash,@user,@purpose,@version,@expires,@protected)
            """, ("hash", proofId), ("protected", codes.Protect(proofId, code)), ("user", user), ("purpose", purpose), ("version", version), ("expires", expires)))
            await insert.ExecuteNonQueryAsync(ct);
        await mailbox.Queue(connection, user, new(recipient, purpose, code, expires,
            purpose == ConfirmPurpose ? "Dans l’application, confirmez votre adresse avec le dernier code et choisissez votre mot de passe." :
            "Dans l’application, réinitialisez votre mot de passe avec le dernier code. Si vous n’avez rien demandé, ignorez ce message.", proofId), ct);
    }

    public async Task Complete(EmailProofInput input, string purpose, CancellationToken ct)
    {
        mailbox.EnsureEnabled();
        var email = IdentityService.Email(input.Email);
        IdentityService.Password(input.NewPassword);
        if (input.Code is null || input.Code.Length != 6 || input.Code.Any(c => c is < '0' or > '9')) throw InvalidProof();
        // Hash for every structurally valid attempt, not only a known account.
        var passwordHash = hasher.HashPassword(hashContext, input.NewPassword!);
        await using var connection = await database.Open(ct);
        await using var transaction = await connection.BeginTransactionAsync(ct);
        Guid user;
        long version;
        bool verified, hasPassword;
        string recipient;
        // Lock account before its proofs/sessions, consistent with login and issuance.
        await using (var lookup = Database.Command(connection,
            "SELECT id,email,email_verified,password_hash IS NOT NULL,credential_version FROM app_user WHERE normalized_email=@email FOR UPDATE", ("email", email.ToUpperInvariant())))
        await using (var reader = await lookup.ExecuteReaderAsync(ct))
        {
            if (!await reader.ReadAsync(ct)) throw InvalidProof();
            user = reader.GetGuid(0); recipient = reader.GetString(1); verified = reader.GetBoolean(2); hasPassword = reader.GetBoolean(3); version = reader.GetInt64(4);
        }
        if (!hasPassword || (purpose == ConfirmPurpose ? verified : !verified)) throw InvalidProof();
        string proofId, protectedHash;
        await using (var proof = Database.Command(connection, """
            SELECT token_hash,protected_code_hash FROM account_email_token
            WHERE user_id=@user AND purpose=@purpose AND credential_version=@version
              AND expires_at>now() AND consumed_at IS NULL AND failed_attempts<5 AND protected_code_hash IS NOT NULL
            ORDER BY created_at DESC LIMIT 1 FOR UPDATE
            """, ("user", user), ("purpose", purpose), ("version", version)))
        await using (var reader = await proof.ExecuteReaderAsync(ct))
        {
            if (!await reader.ReadAsync(ct)) throw InvalidProof();
            proofId = reader.GetString(0); protectedHash = reader.GetString(1);
        }
        if (!codes.Matches(proofId, protectedHash, input.Code))
        {
            await using var failed = Database.Command(connection, """
                UPDATE account_email_token SET failed_attempts=failed_attempts+1,
                  consumed_at=CASE WHEN failed_attempts+1>=5 THEN now() ELSE consumed_at END WHERE token_hash=@id
                """, ("id", proofId));
            await failed.ExecuteNonQueryAsync(ct);
            // Persist the attempt even though the HTTP response is an error.
            await transaction.CommitAsync(ct);
            throw InvalidProof();
        }
        await using (var consume = Database.Command(connection,
            "UPDATE account_email_token SET consumed_at=now() WHERE token_hash=@id", ("id", proofId)))
            await consume.ExecuteNonQueryAsync(ct);
        await using (var update = Database.Command(connection, """
            UPDATE app_user SET password_hash=@hash,email_verified=true,credential_version=credential_version+1,
              failed_attempts=0,locked_until=NULL WHERE id=@user;
            UPDATE account_email_token SET consumed_at=COALESCE(consumed_at,now()) WHERE user_id=@user;
            UPDATE auth_session SET revoked_at=COALESCE(revoked_at,now()) WHERE user_id=@user;
            """, ("hash", passwordHash), ("user", user)))
            await update.ExecuteNonQueryAsync(ct);
        if (purpose == ResetPurpose)
            await mailbox.Queue(connection, user, new(recipient, "PASSWORD_CHANGED", null, null,
                "Votre mot de passe a été réinitialisé et les sessions précédentes ont été révoquées. Reconnectez-vous dans l’application."), ct);
        await transaction.CommitAsync(ct);
    }
}
