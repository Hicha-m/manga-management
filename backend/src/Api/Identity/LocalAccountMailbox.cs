using System.Text.Json;
using MangaManagement.Contracts;
using MangaManagement.Persistence;
using Microsoft.AspNetCore.DataProtection;
using Npgsql;

namespace MangaManagement.Identity;

public sealed record LocalAccountMessage(string Recipient, string Purpose, string? Code, DateTimeOffset? ExpiresAt, string Message);

// This is a local development transport, not an external mail sender or an HTTP inbox.
public sealed class LocalAccountMailbox(IdentitySettings settings, IHostEnvironment environment, IDataProtectionProvider protection, Database database)
{
    private readonly IDataProtector protector = protection.CreateProtector("account-mailbox.v1");
    public void EnsureEnabled()
    {
        if (!settings.LocalMailboxEnabled || !environment.IsDevelopment())
            throw new ApiFailure(503, "EMAIL_DELIVERY_DISABLED", "Ce serveur n’envoie pas encore de codes par e-mail.");
    }

    public async Task Queue(NpgsqlConnection connection, Guid user, LocalAccountMessage message, CancellationToken ct)
    {
        EnsureEnabled();
        var protectedPayload = protector.Protect(JsonSerializer.Serialize(message));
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
    public async Task<IReadOnlyList<LocalAccountMessage>> Read(CancellationToken ct = default)
    {
        EnsureEnabled();
        await using var connection = await database.Open(ct);
        await using var command = Database.Command(connection,
            "SELECT protected_payload FROM local_account_mail WHERE created_at>now()-interval '24 hours' ORDER BY created_at DESC,id LIMIT 20");
        await using var reader = await command.ExecuteReaderAsync(ct);
        var messages = new List<LocalAccountMessage>();
        while (await reader.ReadAsync(ct))
            messages.Add(JsonSerializer.Deserialize<LocalAccountMessage>(protector.Unprotect(reader.GetString(0)))!);
        return messages;
    }
}
