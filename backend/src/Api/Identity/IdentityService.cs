using System.Net.Mail;
using System.Security.Cryptography;
using System.Text;
using MangaManagement.Contracts;
using MangaManagement.Persistence;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.WebUtilities;
using Npgsql;

namespace MangaManagement.Identity;

public sealed class IdentityService(Database database, IdentitySettings settings, IGoogleIdentityVerifier google, AccountEmailService emailActions)
{
    private readonly PasswordHasher<object> hasher = new();
    private readonly object hashContext = new();
    private readonly string dummyHash = new PasswordHasher<object>().HashPassword(new object(), "Dummy credential, never an account");

    internal static string Hash(string value) => Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(value)));
    internal static string Secret() => WebEncoders.Base64UrlEncode(RandomNumberGenerator.GetBytes(32));
    private static ApiFailure InvalidLogin() => new(401, "INVALID_CREDENTIALS", "Connexion impossible avec ces identifiants.");
    internal static string Email(string? email)
    {
        var value = email?.Trim();
        if (value is null || value.Length > 254 || !MailAddress.TryCreate(value, out var address) || address.Address != value)
            throw new ApiFailure(400, "INVALID_REQUEST", "Adresse e-mail invalide.");
        return value;
    }
    internal static void Password(string? password)
    {
        if (password is null || password.Length is < 12 or > 128)
            throw new ApiFailure(400, "INVALID_REQUEST", "Le mot de passe doit contenir de 12 à 128 caractères.");
    }
    private static void Device(DeviceInput input)
    {
        if (input.DeviceId == Guid.Empty || string.IsNullOrWhiteSpace(input.DeviceName) || input.DeviceName.Length > 100 ||
            input.Platform is not ("WINDOWS" or "ANDROID"))
            throw new ApiFailure(400, "INVALID_REQUEST", "Appareil invalide.");
    }

    public async Task Register(PasswordInput input, CancellationToken ct)
    {
        var email = Email(input.Email);
        Password(input.Password);
        Device(input);
        // No external delivery is configured; explicit local mailbox supports verified development accounts.
        if (!settings.AllowUnverifiedEmail && !settings.LocalMailboxEnabled)
            throw new ApiFailure(503, "EMAIL_REGISTRATION_UNAVAILABLE", "L’inscription par e-mail n’est pas encore disponible sur ce serveur.");
        var hash = hasher.HashPassword(hashContext, input.Password!);
        await using var connection = await database.Open(ct);
        await using var transaction = await connection.BeginTransactionAsync(ct);
        if (settings.LocalMailboxEnabled) await AccountEmailService.LockAddress(connection, email, ct);
        await using var command = Database.Command(connection, """
            INSERT INTO app_user(id,email,normalized_email,password_hash)
            VALUES (@id,@email,@normalized,@hash) ON CONFLICT(normalized_email) DO NOTHING RETURNING id
            """, ("id", Guid.NewGuid()), ("email", email), ("normalized", email.ToUpperInvariant()), ("hash", hash));
        if (await command.ExecuteScalarAsync(ct) is Guid id)
        {
            await using var state = Database.Command(connection, "INSERT INTO user_sync_state(user_id) VALUES (@id)", ("id", id));
            await state.ExecuteNonQueryAsync(ct);
        }
        if (settings.LocalMailboxEnabled) await emailActions.RequestInsideTransaction(connection, email, AccountEmailService.ConfirmPurpose, ct);
        await transaction.CommitAsync(ct);
        // Same response for new and existing emails; login is a separate action.
    }

    public async Task<TokenPair> Login(PasswordInput input, CancellationToken ct)
    {
        var email = Email(input.Email);
        Password(input.Password);
        Device(input);
        await using var connection = await database.Open(ct);
        await using var transaction = await connection.BeginTransactionAsync(ct);
        Guid id;
        string? hash;
        bool verified, locked;
        await using (var command = Database.Command(connection, """
            SELECT id,password_hash,email_verified,COALESCE(locked_until>now(),false)
            FROM app_user WHERE normalized_email=@email FOR UPDATE
            """, ("email", email.ToUpperInvariant())))
        await using (var reader = await command.ExecuteReaderAsync(ct))
        {
            if (!await reader.ReadAsync(ct))
            {
                hasher.VerifyHashedPassword(hashContext, dummyHash, input.Password!);
                throw InvalidLogin();
            }
            id = reader.GetGuid(0);
            hash = reader.IsDBNull(1) ? null : reader.GetString(1);
            verified = reader.GetBoolean(2);
            locked = reader.GetBoolean(3);
        }
        var result = hasher.VerifyHashedPassword(hashContext, hash ?? dummyHash, input.Password!);
        if (locked) throw InvalidLogin();
        if (hash is null || result == PasswordVerificationResult.Failed || (!verified && !settings.AllowUnverifiedEmail))
        {
            await using var failure = Database.Command(connection, """
                UPDATE app_user SET failed_attempts=CASE WHEN locked_until<=now() THEN 1 ELSE failed_attempts+1 END,
                locked_until=CASE WHEN (CASE WHEN locked_until<=now() THEN 1 ELSE failed_attempts+1 END)>=5
                    THEN now()+interval '15 minutes' ELSE NULL END WHERE id=@id
                """, ("id", id));
            await failure.ExecuteNonQueryAsync(ct);
            await transaction.CommitAsync(ct);
            throw InvalidLogin();
        }
        await using (var reset = Database.Command(connection, "UPDATE app_user SET failed_attempts=0,locked_until=NULL,password_hash=@hash WHERE id=@id",
            ("id", id), ("hash", result == PasswordVerificationResult.SuccessRehashNeeded ? hasher.HashPassword(hashContext, input.Password!) : hash)))
            await reset.ExecuteNonQueryAsync(ct);
        var pair = await CreateSession(connection, id, input, ct);
        await transaction.CommitAsync(ct);
        return pair;
    }

    public async Task<object> GoogleChallenge(CancellationToken ct)
    {
        if (settings.GoogleClientIds.Length == 0)
            throw new ApiFailure(503, "GOOGLE_NOT_CONFIGURED", "La connexion Google n’est pas configurée.");
        var id = Guid.NewGuid();
        var nonce = Secret();
        await using var connection = await database.Open(ct);
        await using var cleanup = Database.Command(connection, "DELETE FROM google_challenge WHERE id IN (SELECT id FROM google_challenge WHERE expires_at<=now() LIMIT 100)");
        await cleanup.ExecuteNonQueryAsync(ct);
        await using var command = Database.Command(connection, "INSERT INTO google_challenge(id,nonce_hash,expires_at) VALUES (@id,@hash,now()+interval '5 minutes')",
            ("id", id), ("hash", Hash(nonce)));
        await command.ExecuteNonQueryAsync(ct);
        return new { ChallengeId = id, Nonce = nonce, ExpiresIn = 300 };
    }

    public async Task<TokenPair> GoogleLogin(GoogleInput input, CancellationToken ct)
    {
        Device(input);
        if (string.IsNullOrWhiteSpace(input.IdToken) || input.IdToken.Length > 16000 || input.ChallengeId == Guid.Empty)
            throw new ApiFailure(400, "INVALID_REQUEST", "Requête Google invalide.");
        var identity = await google.Verify(input.IdToken);
        var email = Email(identity.Email);
        await using var connection = await database.Open(ct);
        await using var transaction = await connection.BeginTransactionAsync(ct);
        await using (var challenge = Database.Command(connection, "DELETE FROM google_challenge WHERE id=@id AND nonce_hash=@hash AND expires_at>now() RETURNING id",
            ("id", input.ChallengeId), ("hash", Hash(identity.Nonce))))
        {
            if (await challenge.ExecuteScalarAsync(ct) is null)
                throw new ApiFailure(401, "INVALID_GOOGLE_TOKEN", "Défi Google expiré ou déjà utilisé.");
        }
        // Serialize login/provisioning of the same verified Google subject.
        await using (var guard = Database.Command(connection, "SELECT pg_advisory_xact_lock(hashtextextended(@subject,0))", ("subject", identity.Subject)))
            await guard.ExecuteNonQueryAsync(ct);
        Guid id;
        await using (var lookup = Database.Command(connection, "SELECT id FROM app_user WHERE google_subject=@subject", ("subject", identity.Subject)))
        {
            var existing = await lookup.ExecuteScalarAsync(ct);
            if (existing is Guid found) id = found;
            else
            {
                id = Guid.NewGuid();
                await using var create = Database.Command(connection, """
                    INSERT INTO app_user(id,email,normalized_email,google_subject,email_verified)
                    VALUES (@id,@email,@normalized,@subject,true) ON CONFLICT(normalized_email) DO NOTHING RETURNING id
                    """, ("id", id), ("email", email), ("normalized", email.ToUpperInvariant()), ("subject", identity.Subject));
                if (await create.ExecuteScalarAsync(ct) is null)
                {
                    // Consume the challenge even when explicit account linking is needed.
                    await transaction.CommitAsync(ct);
                    throw new ApiFailure(409, "ACCOUNT_LINK_REQUIRED", "Connecte-toi au compte existant ; la liaison explicite reste à implémenter.");
                }
                await using var state = Database.Command(connection, "INSERT INTO user_sync_state(user_id) VALUES (@id)", ("id", id));
                await state.ExecuteNonQueryAsync(ct);
            }
        }
        await using (var guard = Database.Command(connection, "SELECT id FROM app_user WHERE id=@id FOR UPDATE", ("id", id)))
            await guard.ExecuteScalarAsync(ct);
        var pair = await CreateSession(connection, id, input, ct);
        await transaction.CommitAsync(ct);
        return pair;
    }

    private static TokenPair Tokens(Guid user, Guid device, Guid session) =>
        new(Secret(), Secret(), IdentitySettings.AccessMinutes * 60, "Bearer", user, device, session);

    private static async Task<TokenPair> CreateSession(NpgsqlConnection connection, Guid user, DeviceInput device, CancellationToken ct)
    {
        await using (var save = Database.Command(connection, """
            INSERT INTO device(user_id,id,name,platform) VALUES (@user,@device,@name,@platform)
            ON CONFLICT(user_id,id) DO UPDATE SET name=EXCLUDED.name,platform=EXCLUDED.platform,revoked_at=NULL
            """, ("user", user), ("device", device.DeviceId), ("name", device.DeviceName), ("platform", device.Platform)))
            await save.ExecuteNonQueryAsync(ct);
        // One active session per account/device, including after explicit reauthentication.
        await using (var revoke = Database.Command(connection, "UPDATE auth_session SET revoked_at=now() WHERE user_id=@user AND device_id=@device AND revoked_at IS NULL",
            ("user", user), ("device", device.DeviceId)))
            await revoke.ExecuteNonQueryAsync(ct);
        var pair = Tokens(user, device.DeviceId, Guid.NewGuid());
        await using (var save = Database.Command(connection, """
            INSERT INTO auth_session(id,user_id,device_id,access_hash,access_expires_at,refresh_expires_at,absolute_expires_at)
            VALUES (@id,@user,@device,@access,now()+interval '15 minutes',now()+interval '30 days',now()+interval '90 days')
            """, ("id", pair.SessionId), ("user", user), ("device", device.DeviceId), ("access", Hash(pair.AccessToken))))
            await save.ExecuteNonQueryAsync(ct);
        await SaveRefresh(connection, pair, ct);
        return pair;
    }

    private static async Task SaveRefresh(NpgsqlConnection connection, TokenPair pair, CancellationToken ct)
    {
        await using var save = Database.Command(connection, "INSERT INTO auth_refresh_token(token_hash,session_id) VALUES (@hash,@session)",
            ("hash", Hash(pair.RefreshToken)), ("session", pair.SessionId));
        await save.ExecuteNonQueryAsync(ct);
    }

    public async Task<TokenPair> Refresh(string? token, CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(token) || token.Length != 43) throw InvalidLogin();
        var hash = Hash(token);
        await using var connection = await database.Open(ct);
        await using var transaction = await connection.BeginTransactionAsync(ct);
        Guid session;
        await using (var lookup = Database.Command(connection, "SELECT session_id FROM auth_refresh_token WHERE token_hash=@hash", ("hash", hash)))
            session = await lookup.ExecuteScalarAsync(ct) is Guid found ? found : throw InvalidLogin();
        Guid user, device;
        bool active;
        // All rotations and revocations serialize on this row. Reread consumed_at afterwards.
        await using (var lookup = Database.Command(connection, """
            SELECT user_id,device_id,revoked_at IS NULL AND refresh_expires_at>now() AND absolute_expires_at>now()
            FROM auth_session WHERE id=@id FOR UPDATE
            """, ("id", session)))
        await using (var reader = await lookup.ExecuteReaderAsync(ct))
        {
            if (!await reader.ReadAsync(ct)) throw InvalidLogin();
            user = reader.GetGuid(0); device = reader.GetGuid(1); active = reader.GetBoolean(2);
        }
        if (!active) throw InvalidLogin();
        await using (var consume = Database.Command(connection, "UPDATE auth_refresh_token SET consumed_at=now() WHERE token_hash=@hash AND consumed_at IS NULL RETURNING session_id", ("hash", hash)))
        {
            if (await consume.ExecuteScalarAsync(ct) is null)
            {
                await using var revoke = Database.Command(connection, "UPDATE auth_session SET revoked_at=now() WHERE id=@id", ("id", session));
                await revoke.ExecuteNonQueryAsync(ct);
                await transaction.CommitAsync(ct);
                throw InvalidLogin();
            }
        }
        var pair = Tokens(user, device, session);
        await using (var update = Database.Command(connection, """
            UPDATE auth_session SET access_hash=@hash,access_expires_at=now()+interval '15 minutes',
                refresh_expires_at=LEAST(now()+interval '30 days',absolute_expires_at) WHERE id=@id
            """, ("hash", Hash(pair.AccessToken)), ("id", session)))
            await update.ExecuteNonQueryAsync(ct);
        await SaveRefresh(connection, pair, ct);
        await transaction.CommitAsync(ct);
        return pair;
    }

    public async Task<SessionIdentity?> Authenticate(string token, CancellationToken ct)
    {
        if (token.Length != 43) return null;
        await using var connection = await database.Open(ct);
        await using var command = Database.Command(connection, """
            SELECT s.user_id,s.device_id,s.id FROM auth_session s
            JOIN device d ON d.user_id=s.user_id AND d.id=s.device_id
            WHERE s.access_hash=@hash AND s.revoked_at IS NULL AND d.revoked_at IS NULL
              AND s.access_expires_at>now() AND s.absolute_expires_at>now()
            """, ("hash", Hash(token)));
        await using var reader = await command.ExecuteReaderAsync(ct);
        return await reader.ReadAsync(ct) ? new(reader.GetGuid(0), reader.GetGuid(1), reader.GetGuid(2)) : null;
    }

    public async Task Logout(SessionIdentity session, CancellationToken ct)
    {
        await using var connection = await database.Open(ct);
        await using var command = Database.Command(connection, "UPDATE auth_session SET revoked_at=COALESCE(revoked_at,now()) WHERE id=@id AND user_id=@user",
            ("id", session.SessionId), ("user", session.UserId));
        await command.ExecuteNonQueryAsync(ct);
    }

    public async Task<object> Devices(SessionIdentity session, Guid? after, CancellationToken ct)
    {
        await using var connection = await database.Open(ct);
        await using var command = Database.Command(connection, """
            SELECT id,name,platform,revoked_at FROM device WHERE user_id=@user AND (@after::uuid IS NULL OR id>@after)
            ORDER BY id LIMIT 51
            """, ("user", session.UserId), ("after", after));
        await using var reader = await command.ExecuteReaderAsync(ct);
        var rows = new List<object>();
        Guid? cursor = null;
        var more = false;
        while (await reader.ReadAsync(ct))
        {
            if (rows.Count == 50) { more = true; break; }
            cursor = reader.GetGuid(0);
            rows.Add(new { Id = cursor, Name = reader.GetString(1), Platform = reader.GetString(2), RevokedAt = reader.IsDBNull(3) ? (DateTime?)null : reader.GetDateTime(3) });
        }
        return new { Items = rows, NextCursor = more ? cursor : null };
    }

    public async Task RevokeDevice(SessionIdentity session, Guid id, CancellationToken ct)
    {
        await using var connection = await database.Open(ct);
        await using var transaction = await connection.BeginTransactionAsync(ct);
        // Same lock order as login: device then its sessions.
        await using (var command = Database.Command(connection, "UPDATE device SET revoked_at=COALESCE(revoked_at,now()) WHERE user_id=@user AND id=@id", ("user", session.UserId), ("id", id)))
            if (await command.ExecuteNonQueryAsync(ct) == 0)
                throw new ApiFailure(404, "NOT_FOUND", "Appareil introuvable.");
        await using (var command = Database.Command(connection, "UPDATE auth_session SET revoked_at=COALESCE(revoked_at,now()) WHERE user_id=@user AND device_id=@id", ("user", session.UserId), ("id", id)))
            await command.ExecuteNonQueryAsync(ct);
        await transaction.CommitAsync(ct);
    }
}
