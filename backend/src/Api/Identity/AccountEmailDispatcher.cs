using System.Text.Json;
using MangaManagement.Persistence;
using Microsoft.AspNetCore.DataProtection;

namespace MangaManagement.Identity;

// Durable transactional queue. SMTP can accept a message before the process loses
// its acknowledgement: delivery is at least once, with a stable Message-ID.
public sealed class AccountEmailDispatcher(IdentitySettings settings, Database database,
    IDataProtectionProvider protection, AccountEmailTransport transport, ILogger<AccountEmailDispatcher> logger) : BackgroundService
{
    private readonly IDataProtector protector = protection.CreateProtector("account-mailbox.v1");
    public async Task<bool> DispatchOne(CancellationToken ct = default)
    {
        if (!settings.EmailActionsEnabled || settings.LocalMailboxEnabled) return false;
        await using var connection = await database.Open(ct);
        await using (var cleanup = Database.Command(connection, """
            DELETE FROM account_email_outbox WHERE id IN
              (SELECT id FROM account_email_outbox WHERE created_at<now()-interval '24 hours' ORDER BY created_at LIMIT 100)
            """))
            await cleanup.ExecuteNonQueryAsync(ct);
        await using var transaction = await connection.BeginTransactionAsync(ct);
        Guid id;
        string payload;
        int attempts;
        DateTime expires;
        await using (var query = Database.Command(connection, """
            SELECT id,protected_payload,attempts,expires_at FROM account_email_outbox
            WHERE delivery_mode=@mode AND completed_at IS NULL AND next_attempt_at<=now()
            ORDER BY next_attempt_at,id LIMIT 1 FOR UPDATE SKIP LOCKED
            """, ("mode", settings.EmailDelivery)))
        await using (var reader = await query.ExecuteReaderAsync(ct))
        {
            if (!await reader.ReadAsync(ct)) return false;
            id = reader.GetGuid(0); payload = reader.GetString(1); attempts = reader.GetInt32(2); expires = reader.GetDateTime(3);
        }
        string? outcome = null;
        if (expires <= DateTime.UtcNow) outcome = "EXPIRED";
        else
        {
            try
            {
                var message = JsonSerializer.Deserialize<AccountEmailMessage>(protector.Unprotect(payload))!;
                if (message.Code is not null)
                {
                    await using var valid = Database.Command(connection, """
                        SELECT EXISTS(SELECT 1 FROM account_email_token WHERE token_hash=@proof
                          AND consumed_at IS NULL AND expires_at>now() AND failed_attempts<5)
                        """, ("proof", message.ProofId));
                    if (await valid.ExecuteScalarAsync(ct) is not true) outcome = "INVALIDATED";
                }
                if (outcome is null)
                {
                    await transport.Send(id, message, ct);
                    outcome = "SENT";
                }
            }
            catch (OperationCanceledException) when (ct.IsCancellationRequested) { throw; }
            catch (Exception error)
            {
                // Neither payload, recipient, credential nor provider response is logged.
                logger.LogWarning("Email delivery deferred ({Type}), message {Id}", error.GetType().Name, id);
                if (attempts + 1 >= 10) outcome = "FAILED";
            }
        }
        await using var update = Database.Command(connection, """
            UPDATE account_email_outbox SET attempts=attempts+1,outcome=@outcome,
              completed_at=CASE WHEN @done THEN now() ELSE NULL END,
              next_attempt_at=now()+make_interval(secs=>@delay) WHERE id=@id
            """, ("id", id), ("outcome", outcome), ("done", outcome is not null), ("delay", Math.Min(300, 5 * (1 << attempts))));
        await update.ExecuteNonQueryAsync(ct);
        await transaction.CommitAsync(ct);
        return true;
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        if (!settings.EmailActionsEnabled || settings.LocalMailboxEnabled) return;
        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                if (await DispatchOne(stoppingToken)) continue;
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested) { break; }
            catch (Exception error) { logger.LogWarning("Email queue unavailable ({Type})", error.GetType().Name); }
            try { await Task.Delay(TimeSpan.FromSeconds(2), stoppingToken); }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested) { break; }
        }
    }
}
