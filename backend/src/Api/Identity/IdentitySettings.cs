using Npgsql;

namespace MangaManagement.Identity;

public sealed class IdentitySettings
{
    public bool AllowUnverifiedEmail { get; init; }
    public string EmailDelivery { get; init; } = "Disabled";
    public bool LocalMailboxEnabled => EmailDelivery == "LocalMailbox";
    public string[] GoogleClientIds { get; init; } = [];
    public const int AccessMinutes = 15;
    public const int RefreshDays = 30;
    public const int AbsoluteDays = 90;

    public static (IdentitySettings Settings, NpgsqlDataSource Source) Load(IConfiguration configuration, bool development)
    {
        var settings = configuration.GetSection("Identity").Get<IdentitySettings>() ?? new();
        if (settings.EmailDelivery is not ("Disabled" or "LocalMailbox"))
            throw new InvalidOperationException("Only Disabled or LocalMailbox email delivery is currently supported.");
        if (settings.LocalMailboxEnabled && !development)
            throw new InvalidOperationException("Local email mailbox is restricted to Development.");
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
