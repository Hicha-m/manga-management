using System.Text.Json;
using Microsoft.AspNetCore.DataProtection;
using System.Threading.RateLimiting;
using MangaManagement.Contracts;
using MangaManagement.Identity;
using MangaManagement.Persistence;
using MangaManagement.Synchronization;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.RateLimiting;
using Npgsql;

var builder = WebApplication.CreateBuilder(args);
var (settings, source) = IdentitySettings.Load(builder.Configuration, builder.Environment.IsDevelopment());
builder.WebHost.ConfigureKestrel(options => options.Limits.MaxRequestBodySize = 128 * 1024);
builder.Services.Configure<RouteHandlerOptions>(options => options.ThrowOnBadRequest = true);
builder.Services.ConfigureHttpJsonOptions(options =>
{
    options.SerializerOptions.PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower;
    options.SerializerOptions.UnmappedMemberHandling = System.Text.Json.Serialization.JsonUnmappedMemberHandling.Disallow;
});
builder.Services.AddSingleton(settings);
builder.Services.AddSingleton<NpgsqlDataSource>(_ => source);
builder.Services.AddSingleton<Database>();
builder.Services.AddSingleton<SyncService>();
builder.Services.AddSingleton<IdentityService>();
builder.Services.AddDataProtection().SetApplicationName("manga-management.local-mail.v1");
builder.Services.AddSingleton<AccountEmailQueue>();
builder.Services.AddSingleton<AccountEmailService>();
builder.Services.AddSingleton<EmailCodeProtection>();
builder.Services.AddHttpClient("account-email", client => client.Timeout = TimeSpan.FromSeconds(15))
    .ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false });
builder.Services.AddSingleton<AccountEmailTransport>();
builder.Services.AddHostedService<AccountEmailDispatcher>();
builder.Services.AddSingleton<IGoogleIdentityVerifier, GoogleIdentityVerifier>();
builder.Services.AddAuthentication(SessionAuthentication.SchemeName)
    .AddScheme<AuthenticationSchemeOptions, SessionAuthentication>(SessionAuthentication.SchemeName, _ => { });
builder.Services.AddAuthorization();
builder.Services.AddRateLimiter(options =>
{
    options.AddPolicy("api", context => RateLimitPartition.GetFixedWindowLimiter(
        context.Connection.RemoteIpAddress?.ToString() ?? "unknown", _ => new FixedWindowRateLimiterOptions
        {
            PermitLimit = 60,
            Window = TimeSpan.FromMinutes(1),
            QueueLimit = 0,
            AutoReplenishment = true
        }));
    options.AddPolicy("email", context => RateLimitPartition.GetFixedWindowLimiter(
        context.Connection.RemoteIpAddress?.ToString() ?? "unknown", _ => new FixedWindowRateLimiterOptions
        {
            PermitLimit = 20,
            Window = TimeSpan.FromMinutes(10),
            QueueLimit = 0,
            AutoReplenishment = true
        }));
    options.OnRejected = async (context, _) =>
    {
        var seconds = context.Lease.TryGetMetadata(MetadataName.RetryAfter, out var retry) ? Math.Ceiling(retry.TotalSeconds) : 60;
        context.HttpContext.Response.Headers.RetryAfter = seconds.ToString(System.Globalization.CultureInfo.InvariantCulture);
        await ApiErrors.Write(context.HttpContext, 429, "RATE_LIMITED", "Trop de demandes. Réessayez après le délai indiqué.");
    };
});

var app = builder.Build();
if (args.Contains("--migrate", StringComparer.Ordinal))
{
    await app.Services.GetRequiredService<Database>().Migrate();
    Console.WriteLine("Database migrations applied.");
    return;
}

if (args.Contains("--local-mailbox", StringComparer.Ordinal))
{
    var messages = await app.Services.GetRequiredService<AccountEmailQueue>().Read();
    Console.WriteLine(JsonSerializer.Serialize(messages, new JsonSerializerOptions { PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower, WriteIndented = true }));
    return;
}

app.Use(async (context, next) =>
{
    context.Response.Headers["X-Request-Id"] = context.TraceIdentifier;
    context.Response.Headers.CacheControl = "no-store";
    try
    {
        if (!app.Environment.IsDevelopment() && !context.Request.IsHttps)
        {
            await ApiErrors.Write(context, 400, "HTTPS_REQUIRED", "HTTPS requis.");
            return;
        }
        if (context.Request.ContentLength > 128 * 1024)
            throw new ApiFailure(413, "PAYLOAD_TOO_LARGE", "Requête trop volumineuse.");
        await next(context);
        if (context.Response.StatusCode >= 400 && !context.Response.HasStarted)
        {
            var code = context.Response.StatusCode switch
            {
                404 => "NOT_FOUND",
                405 => "METHOD_NOT_ALLOWED",
                415 => "UNSUPPORTED_MEDIA_TYPE",
                _ => "INVALID_REQUEST"
            };
            await ApiErrors.Write(context, context.Response.StatusCode, code, "Requête impossible.");
        }
    }
    catch (ApiFailure error) { await ApiErrors.Write(context, error.Status, error.Code, error.Message); }
    catch (BadHttpRequestException error)
    {
        await ApiErrors.Write(context, error.StatusCode, error.StatusCode == 413 ? "PAYLOAD_TOO_LARGE" : "INVALID_REQUEST", "Requête invalide.");
    }
    catch (OperationCanceledException) when (context.RequestAborted.IsCancellationRequested) { }
    catch (Exception error) when (error is NpgsqlException or TimeoutException or HttpRequestException)
    {
        // Do not log exception messages: they may contain SQL, credentials or external payloads.
        app.Logger.LogWarning("Dependency failure ({Type}), request {RequestId}", error.GetType().Name, context.TraceIdentifier);
        await ApiErrors.Write(context, 503, "TEMPORARILY_UNAVAILABLE", "Service temporairement indisponible.");
    }
    catch (Exception error)
    {
        app.Logger.LogError("Unhandled failure ({Type}), request {RequestId}", error.GetType().Name, context.TraceIdentifier);
        await ApiErrors.Write(context, 500, "INTERNAL_ERROR", "Erreur interne.");
    }
});
app.UseRateLimiter();
app.UseAuthentication();
app.UseAuthorization();
app.MapGet("/health/live", () => Results.Ok(new { Status = "live" }));
app.MapGet("/health/ready", async (Database db, CancellationToken ct) =>
{
    if (!await db.Ready(ct)) throw new ApiFailure(503, "DATABASE_NOT_MIGRATED", "Migration requise.");
    return Results.Ok(new { Status = "ready" });
});
var api = app.MapGroup("/v1").RequireRateLimiting("api");
api.MapGet("/capabilities", (IdentitySettings settings) => new
{
    ApiVersion = 1,
    SyncEnabled = true,
    SyncSchemaVersion = 1,
    PasswordRegistrationEnabled = settings.AllowUnverifiedEmail || settings.EmailActionsEnabled,
    EmailVerificationRequired = !settings.AllowUnverifiedEmail,
    EmailActionsEnabled = settings.EmailActionsEnabled,
    EmailDeliveryMode = settings.DeliveryMode,
    GoogleEnabled = settings.GoogleClientIds.Length > 0,
    AccessTokenSeconds = IdentitySettings.AccessMinutes * 60,
    MaxRequestBytes = 128 * 1024,
    DevicePageSize = 50
});
var auth = api.MapGroup("/auth");
auth.MapPost("/register", async (PasswordInput input, IdentityService identity, IdentitySettings settings, CancellationToken ct) =>
{
    await identity.Register(input, ct);
    return Results.Json(new { Message = "Si le compte est éligible, les instructions de confirmation sont disponibles par e-mail.", VerificationRequired = !settings.AllowUnverifiedEmail, DeliveryMode = settings.DeliveryMode }, statusCode: 202);
}).RequireRateLimiting("email");
auth.MapPost("/login", async (PasswordInput input, IdentityService identity, CancellationToken ct) => await identity.Login(input, ct));
auth.MapPost("/email/confirmation-request", async (EmailRequestInput input, AccountEmailService email, CancellationToken ct) =>
{
    await email.Request(input.Email, AccountEmailService.ConfirmPurpose, ct);
    return Results.Json(new { Message = "Si le compte est éligible, les instructions sont disponibles par e-mail." }, statusCode: 202);
}).RequireRateLimiting("email");
auth.MapPost("/email/confirm", async (EmailProofInput input, AccountEmailService email, CancellationToken ct) =>
{
    await email.Complete(input, AccountEmailService.ConfirmPurpose, ct);
    return Results.NoContent();
}).RequireRateLimiting("email");
auth.MapPost("/password/reset-request", async (EmailRequestInput input, AccountEmailService email, CancellationToken ct) =>
{
    await email.Request(input.Email, AccountEmailService.ResetPurpose, ct);
    return Results.Json(new { Message = "Si le compte est éligible, les instructions sont disponibles par e-mail." }, statusCode: 202);
}).RequireRateLimiting("email");
auth.MapPost("/password/reset", async (EmailProofInput input, AccountEmailService email, CancellationToken ct) =>
{
    await email.Complete(input, AccountEmailService.ResetPurpose, ct);
    return Results.NoContent();
}).RequireRateLimiting("email");
auth.MapPost("/refresh", async (RefreshInput input, IdentityService identity, CancellationToken ct) => await identity.Refresh(input.RefreshToken, ct));
auth.MapPost("/google/challenge", async (IdentityService identity, CancellationToken ct) => await identity.GoogleChallenge(ct));
auth.MapPost("/google", async (GoogleInput input, IdentityService identity, CancellationToken ct) => await identity.GoogleLogin(input, ct));
auth.MapPost("/logout", async (HttpContext context, IdentityService identity, CancellationToken ct) =>
{
    await identity.Logout(SessionAuthentication.Current(context.User), ct);
    return Results.NoContent();
}).RequireAuthorization();
api.MapGet("/me", (HttpContext context) =>
{
    var session = SessionAuthentication.Current(context.User);
    return new { Id = session.UserId, session.DeviceId, session.SessionId };
}).RequireAuthorization();
api.MapGet("/devices", async (Guid? after, HttpContext context, IdentityService identity, CancellationToken ct) =>
    await identity.Devices(SessionAuthentication.Current(context.User), after, ct)).RequireAuthorization();
api.MapDelete("/devices/{id:guid}", async (Guid id, HttpContext context, IdentityService identity, CancellationToken ct) =>
{
    await identity.RevokeDevice(SessionAuthentication.Current(context.User), id, ct);
    return Results.NoContent();
}).RequireAuthorization();

var sync = api.MapGroup("/sync").RequireAuthorization();
sync.MapPost("/push", async (PushInput input, HttpContext context, SyncService service, CancellationToken ct) =>
    await service.Push(SessionAuthentication.Current(context.User), input, ct));
sync.MapGet("/pull", async (string? cursor, int? limit, HttpContext context, SyncService service, CancellationToken ct) =>
    await service.Pull(SessionAuthentication.Current(context.User), cursor, limit ?? 200, ct));
sync.MapPost("/snapshots", async (HttpContext context, SyncService service, CancellationToken ct) =>
    await service.Snapshot(SessionAuthentication.Current(context.User), ct));
sync.MapGet("/snapshots/{id:guid}/pages", async (Guid id, Guid? after, int? limit, HttpContext context, SyncService service, CancellationToken ct) =>
    await service.SnapshotPage(SessionAuthentication.Current(context.User), id, after, limit ?? 200, ct));
api.MapGet("/library/entries/{id:guid}/history", async (Guid id, long? before, HttpContext context, SyncService service, CancellationToken ct) =>
    await service.History(SessionAuthentication.Current(context.User), id, before, ct)).RequireAuthorization();

await app.RunAsync();

public partial class Program;
