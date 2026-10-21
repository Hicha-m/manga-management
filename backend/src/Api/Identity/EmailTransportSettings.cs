using System.Net;
using System.Net.Mail;

namespace MangaManagement.Identity;

public sealed class EmailTransportSettings
{
    public string From { get; init; } = "";
    public string SmtpHost { get; init; } = "";
    public int SmtpPort { get; init; } = 587;
    public string SmtpSecurity { get; init; } = "StartTls";
    public string? SmtpUsername { get; init; }
    public string? SmtpPassword { get; init; }
    public string? ApiKey { get; init; }

    public void Validate(string mode, bool development)
    {
        if (!MailAddress.TryCreate(From, out var address) || address.Address != From || From.Contains('\r') || From.Contains('\n'))
            throw new InvalidOperationException("A single valid email sender address is required.");
        if (mode == "Resend")
        {
            if (string.IsNullOrWhiteSpace(ApiKey) || ApiKey.Any(char.IsWhiteSpace))
                throw new InvalidOperationException("The email API key is required.");
            return;
        }
        if (string.IsNullOrWhiteSpace(SmtpHost) || SmtpHost.Any(char.IsWhiteSpace) || SmtpPort is < 1 or > 65535 ||
            SmtpSecurity is not ("None" or "StartTls" or "SslOnConnect"))
            throw new InvalidOperationException("SMTP host, port and security mode are invalid.");
        if (SmtpSecurity == "None" && (!development || !(SmtpHost.Equals("localhost", StringComparison.OrdinalIgnoreCase) ||
                IPAddress.TryParse(SmtpHost, out var ip) && IPAddress.IsLoopback(ip))))
            throw new InvalidOperationException("Unencrypted SMTP is restricted to Development loopback (Mailpit).");
        if (string.IsNullOrWhiteSpace(SmtpUsername) != string.IsNullOrWhiteSpace(SmtpPassword))
            throw new InvalidOperationException("SMTP username and password must be configured together.");
        if (SmtpSecurity == "None" && !string.IsNullOrEmpty(SmtpPassword))
            throw new InvalidOperationException("SMTP credentials require TLS.");
    }
}
