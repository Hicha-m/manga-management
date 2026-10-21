using Npgsql;

namespace MangaManagement.Identity;

public sealed class IdentitySettings
{
    public bool AllowUnverifiedEmail { get; init; }
    public bool? EmailEnabled { get; init; }
    public string EmailDelivery { get; init; } = "Disabled";
    public bool EmailActionsEnabled => EmailEnabled != false && EmailDelivery != "Disabled";
    public bool LocalMailboxEnabled => EmailActionsEnabled && EmailDelivery == "LocalMailbox";
    public string DeliveryMode => !EmailActionsEnabled ? "disabled" : LocalMailboxEnabled ? "local_mailbox" : EmailDelivery.ToLowerInvariant();
    public EmailTransportSettings EmailTransport { get; init; } = new();
    public string[] GoogleClientIds { get; init; } = [];
    public const int AccessMinutes = 15;
    public const int RefreshDays = 30;
    public const int AbsoluteDays = 90;

    public static (IdentitySettings Settings, NpgsqlDataSource Source) Load(IConfiguration configuration, bool development)
    {
        var settings = configuration.GetSection("Identity").Get<IdentitySettings>() ?? new();
        if (settings.EmailDelivery is not ("Disabled" or "LocalMailbox" or "Smtp" or "Resend"))
            throw new InvalidOperationException("Unknown email delivery mode.");
        if (settings.EmailEnabled == true && settings.EmailDelivery == "Disabled")
            throw new InvalidOperationException("Select an email delivery mode when email is enabled.");
        if (settings.LocalMailboxEnabled && !development)
            throw new InvalidOperationException("Local email mailbox is restricted to Development.");
        if (settings.EmailActionsEnabled && !settings.LocalMailboxEnabled)
            settings.EmailTransport.Validate(settings.EmailDelivery, development);
        if (settings.AllowUnverifiedEmail && !development)
            throw new InvalidOperationException("Unverified email login is restricted to Development.");
        if (settings.GoogleClientIds.Any(string.IsNullOrWhiteSpace))
            throw new InvalidOperationException("Google client IDs must not be empty.");
        var connection = configuration.GetConnectionString("Database");
        if (string.IsNullOrWhiteSpace(connection))
            throw new InvalidOperationException("ConnectionStrings__Database is required.");
        var parsed = new NpgsqlConnectionStringBuilder(connection);
        if (string.IsNullOrWhiteSpace(parsed.Host) || string.IsNullOrWhiteSpace(parsed.Database) ||
            string.IsNullOrWhiteSpace(parsed.Username) || string.IsNullOrWhiteSpace(parsed.Password))
            throw new InvalidOperationException("Database host, name, username and password are required.");
        // Bound pool footprint; no secret or parameter logging.
        parsed.MaxPoolSize = 10;
        parsed.Timeout = 5;
        parsed.CommandTimeout = 10;
        parsed.IncludeErrorDetail = false;
        parsed.LogParameters = false;
        if (!development && parsed.SslMode is not (SslMode.VerifyFull))
            throw new InvalidOperationException("Production PostgreSQL requires SSL Mode=VerifyFull.");
        return (settings, NpgsqlDataSource.Create(parsed.ConnectionString));
    }
}
