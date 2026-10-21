using System.Text.Json;
using MangaManagement.Contracts;
using MangaManagement.Persistence;
using Microsoft.AspNetCore.DataProtection;
using Npgsql;

namespace MangaManagement.Identity;

public sealed record AccountEmailMessage(string Recipient, string Purpose, string? Code, DateTimeOffset? ExpiresAt, string Message, string? ProofId = null);

// Queue with the account transaction; network delivery runs only after commit.
// Reading messages is an explicit Development/LocalMailbox operator action.
public sealed class AccountEmailQueue(IdentitySettings settings, IHostEnvironment environment, IDataProtectionProvider protection, Database database)
{
    private readonly IDataProtector protector = protection.CreateProtector("account-mailbox.v1");
    public void EnsureEnabled()
    {
        if (!settings.EmailActionsEnabled)
            throw new ApiFailure(503, "EMAIL_DELIVERY_DISABLED", "L’envoi de codes par e-mail est désactivé sur ce serveur.");
    }

    public async Task Queue(NpgsqlConnection connection, Guid user, AccountEmailMessage message, CancellationToken ct)
    {
        EnsureEnabled();
        var protectedPayload = protector.Protect(JsonSerializer.Serialize(message));
        if (!settings.LocalMailboxEnabled)
        {
            await using var queue = Database.Command(connection,
                "INSERT INTO account_email_outbox(id,user_id,delivery_mode,protected_payload,expires_at) VALUES(@id,@user,@mode,@payload,@expires)",
                ("id", Guid.NewGuid()), ("user", user), ("mode", settings.EmailDelivery), ("payload", protectedPayload),
                ("expires", message.ExpiresAt ?? DateTimeOffset.UtcNow.AddHours(24)));
            await queue.ExecuteNonQueryAsync(ct);
            return;
        }
        await using (var cleanup = Database.Command(connection, """
            DELETE FROM local_account_mail WHERE id IN
              (SELECT id FROM local_account_mail WHERE created_at<now()-interval '24 hours' ORDER BY created_at LIMIT 100);
            DELETE FROM local_account_mail WHERE id IN
              (SELECT id FROM local_account_mail WHERE user_id=@user ORDER BY created_at DESC OFFSET 19 LIMIT 100);
            """, ("user", user)))
            await cleanup.ExecuteNonQueryAsync(ct);
        await using var insert = Database.Command(connection,
            "INSERT INTO local_account_mail(id,user_id,protected_payload) VALUES (@id,@user,@payload)",
            ("id", Guid.NewGuid()), ("user", user), ("payload", protectedPayload));
        await insert.ExecuteNonQueryAsync(ct);
    }

    // Explicit operator CLI only; no route calls this method. Never send these results to API clients.
    public async Task<IReadOnlyList<AccountEmailMessage>> Read(CancellationToken ct = default)
    {
        if (!settings.LocalMailboxEnabled || !environment.IsDevelopment())
            throw new InvalidOperationException("The operator mailbox is only available in Development LocalMailbox mode.");
        await using var connection = await database.Open(ct);
        await using var command = Database.Command(connection,
            "SELECT protected_payload FROM local_account_mail WHERE created_at>now()-interval '24 hours' ORDER BY created_at DESC,id LIMIT 20");
        await using var reader = await command.ExecuteReaderAsync(ct);
        var messages = new List<AccountEmailMessage>();
        while (await reader.ReadAsync(ct))
            messages.Add(JsonSerializer.Deserialize<AccountEmailMessage>(protector.Unprotect(reader.GetString(0)))!);
        return messages;
    }
}
