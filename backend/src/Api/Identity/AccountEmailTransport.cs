using System.Net.Http.Headers;
using System.Net.Http.Json;
using MailKit.Security;
using MimeKit;

namespace MangaManagement.Identity;

public sealed class AccountEmailTransport(IdentitySettings settings, IHttpClientFactory clients)
{
    public static string Subject(AccountEmailMessage message) => message.Purpose switch
    {
        AccountEmailService.ConfirmPurpose => "Confirmez votre adresse — Gestionnaire de mangas",
        AccountEmailService.ResetPurpose => "Réinitialisez votre mot de passe — Gestionnaire de mangas",
        _ => "Votre mot de passe a été modifié — Gestionnaire de mangas"
    };
    public static string Text(AccountEmailMessage message) => message.Code is null ? message.Message :
        $"{message.Message}\n\nCode : {message.Code}\nValable 10 minutes, à usage unique. Ne partagez pas ce code.\n";

    public async Task Send(Guid id, AccountEmailMessage message, CancellationToken ct)
    {
        var config = settings.EmailTransport;
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(ct);
        timeout.CancelAfter(TimeSpan.FromSeconds(15));
        if (settings.EmailDelivery == "Smtp")
        {
            using var smtp = new MailKit.Net.Smtp.SmtpClient();
            smtp.Timeout = 15000;
            var security = config.SmtpSecurity switch
            {
                "None" => SecureSocketOptions.None,
                "SslOnConnect" => SecureSocketOptions.SslOnConnect,
                _ => SecureSocketOptions.StartTls
            };
            using var mail = new MimeMessage();
            mail.From.Add(MailboxAddress.Parse(config.From));
            mail.To.Add(MailboxAddress.Parse(message.Recipient));
            mail.Subject = Subject(message);
            mail.MessageId = $"{id:N}@{config.From.Split('@')[1]}";
            mail.Body = new TextPart("plain") { Text = Text(message) };
            await smtp.ConnectAsync(config.SmtpHost, config.SmtpPort, security, timeout.Token);
            if (!string.IsNullOrEmpty(config.SmtpUsername))
                await smtp.AuthenticateAsync(config.SmtpUsername, config.SmtpPassword!, timeout.Token);
            await smtp.SendAsync(mail, timeout.Token);
            await smtp.DisconnectAsync(true, timeout.Token);
            return;
        }
        if (settings.EmailDelivery != "Resend") throw new InvalidOperationException("No network email transport selected.");
        using var request = new HttpRequestMessage(HttpMethod.Post, "https://api.resend.com/emails");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", config.ApiKey);
        request.Headers.Add("Idempotency-Key", $"account-email/{id:N}");
        request.Content = JsonContent.Create(new { from = config.From, to = new[] { message.Recipient }, subject = Subject(message), text = Text(message) });
        using var client = clients.CreateClient("account-email");
        using var response = await client.SendAsync(request, HttpCompletionOption.ResponseHeadersRead, timeout.Token);
        if (!response.IsSuccessStatusCode)
            throw new HttpRequestException("Email API rejected delivery.", null, response.StatusCode);
    }
}
