using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.RegularExpressions;
using MangaManagement.Contracts;
using MangaManagement.Identity;
using MangaManagement.Persistence;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging.Abstractions;
using Xunit;

namespace Api.Tests;

public sealed class DeliveryFactory(IdentitySettings settings, IHttpClientFactory? clients = null) : WebApplicationFactory<Program>
{
    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Development");
        builder.ConfigureServices(services =>
        {
            services.RemoveAll<IdentitySettings>(); services.AddSingleton(settings);
            // Explicit stepping makes retry/restart/expiry assertions deterministic.
            var worker = services.First(d => d.ServiceType == typeof(IHostedService) && d.ImplementationType == typeof(AccountEmailDispatcher));
            services.Remove(worker);
            if (clients is not null) { services.RemoveAll<IHttpClientFactory>(); services.AddSingleton(clients); }
        });
    }
    public AccountEmailDispatcher Dispatcher() => new(settings, Services.GetRequiredService<Database>(),
        Services.GetRequiredService<IDataProtectionProvider>(), Services.GetRequiredService<AccountEmailTransport>(), NullLogger<AccountEmailDispatcher>.Instance);
}

public sealed class EmailDeliveryTests
{
    private static readonly JsonSerializerOptions Json = new() { PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower };
    private const string Password = "Synthetic email delivery 2026!";
    private static PasswordInput Account() => new($"delivery-{Guid.NewGuid():N}@example.invalid", Password, Guid.NewGuid(), "Email delivery test", "WINDOWS");
    private static IdentitySettings Smtp() => new()
    {
        EmailEnabled = true,
        EmailDelivery = "Smtp",
        EmailTransport = new() { From = "noreply@test.test", SmtpHost = "127.0.0.1", SmtpPort = int.Parse(Environment.GetEnvironmentVariable("MANGA_TEST_SMTP_PORT")!), SmtpSecurity = "None" }
    };
    private static async Task Execute(DeliveryFactory factory, string sql, params (string, object?)[] parameters)
    {
        await using var connection = await factory.Services.GetRequiredService<Database>().Open();
        await using var command = Database.Command(connection, sql, parameters); await command.ExecuteNonQueryAsync();
    }
    private static async Task<object?> Scalar(DeliveryFactory factory, string sql)
    {
        await using var connection = await factory.Services.GetRequiredService<Database>().Open();
        await using var command = Database.Command(connection, sql); return await command.ExecuteScalarAsync();
    }
    private static async Task<JsonElement> Received(string recipient)
    {
        using var http = new HttpClient { BaseAddress = new Uri(Environment.GetEnvironmentVariable("MANGA_TEST_MAILPIT_URL")!) };
        using var list = JsonDocument.Parse(await http.GetStringAsync("/api/v1/search?query=" + Uri.EscapeDataString("to:" + recipient)));
        var message = list.RootElement.GetProperty("messages").EnumerateArray().First();
        using var full = JsonDocument.Parse(await http.GetStringAsync("/api/v1/message/" + message.GetProperty("ID").GetString()));
        return full.RootElement.Clone();
    }

    [Fact]
    public async Task SMTP_Mailpit_delivers_confirmation_reset_and_notice_without_real_credentials()
    {
        var settings = Smtp(); settings.EmailTransport.Validate("Smtp", true);
        using var factory = new DeliveryFactory(settings); using var http = factory.CreateClient();
        await factory.Services.GetRequiredService<Database>().Migrate();
        var account = Account();
        var signup = await http.PostAsJsonAsync("/v1/auth/register", account, Json);
        Assert.Equal(HttpStatusCode.Accepted, signup.StatusCode);
        Assert.Contains("smtp", await signup.Content.ReadAsStringAsync());
        Assert.True(await factory.Dispatcher().DispatchOne());
        var mail = await Received(account.Email!);
        Assert.Equal("noreply@test.test", mail.GetProperty("From").GetProperty("Address").GetString());
        var text = mail.GetProperty("Text").GetString()!;
        var code = Regex.Match(text, @"Code : ([0-9]{6})").Groups[1].Value;
        Assert.Equal(6, code.Length); Assert.Contains("10 minutes", text); Assert.DoesNotContain(Password, text);
        Assert.Equal(HttpStatusCode.NoContent, (await http.PostAsJsonAsync("/v1/auth/email/confirm", new EmailProofInput(account.Email, code, Password), Json)).StatusCode);
        var login = await http.PostAsJsonAsync("/v1/auth/login", account, Json); login.EnsureSuccessStatusCode();
        var pair = await login.Content.ReadFromJsonAsync<TokenPair>(Json);
        Assert.Equal(HttpStatusCode.Accepted, (await http.PostAsJsonAsync("/v1/auth/password/reset-request", new EmailRequestInput(account.Email), Json)).StatusCode);
        Assert.True(await factory.Dispatcher().DispatchOne());
        var reset = await Received(account.Email!);
        code = Regex.Match(reset.GetProperty("Text").GetString()!, @"Code : ([0-9]{6})").Groups[1].Value;
        Assert.Equal(HttpStatusCode.NoContent, (await http.PostAsJsonAsync("/v1/auth/password/reset", new EmailProofInput(account.Email, code, Password + "new"), Json)).StatusCode);
        Assert.True(await factory.Dispatcher().DispatchOne());
        var notice = await Received(account.Email!);
        Assert.Contains("réinitialisé", notice.GetProperty("Text").GetString());
        Assert.DoesNotContain("Code :", notice.GetProperty("Text").GetString());
        Assert.Equal(HttpStatusCode.Unauthorized, (await http.PostAsJsonAsync("/v1/auth/refresh", new RefreshInput(pair!.RefreshToken), Json)).StatusCode);
        await Assert.ThrowsAsync<InvalidOperationException>(() => factory.Services.GetRequiredService<AccountEmailQueue>().Read());
    }

    private sealed class FakeApi : HttpMessageHandler, IHttpClientFactory
    {
        public int Calls;
        public bool Fail = true;
        public readonly List<string> Idempotency = [];
        public HttpClient CreateClient(string name) => new(this, false);
        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken ct)
        {
            Calls++;
            Assert.Equal("https://api.resend.com/emails", request.RequestUri!.ToString());
            Assert.Equal("Bearer", request.Headers.Authorization!.Scheme);
            Assert.Equal("synthetic-key-never-valid", request.Headers.Authorization.Parameter);
            Idempotency.Add(request.Headers.GetValues("Idempotency-Key").Single());
            using var body = JsonDocument.Parse(await request.Content!.ReadAsStringAsync(ct));
            Assert.Equal("noreply@test.test", body.RootElement.GetProperty("from").GetString());
            Assert.Single(body.RootElement.GetProperty("to").EnumerateArray());
            Assert.Contains("Code :", body.RootElement.GetProperty("text").GetString());
            return new(Fail ? HttpStatusCode.ServiceUnavailable : HttpStatusCode.OK) { Content = JsonContent.Create(new { id = "synthetic" }) };
        }
    }
    private static IdentitySettings Resend(bool enabled = true) => new()
    {
        EmailEnabled = enabled,
        EmailDelivery = "Resend",
        EmailTransport = new() { From = "noreply@test.test", ApiKey = "synthetic-key-never-valid" }
    };

    [Fact]
    public async Task Durable_API_queue_retries_after_restart_with_same_id_and_never_stores_cleartext()
    {
        using var api = new FakeApi(); var settings = Resend(); var account = Account();
        using (var first = new DeliveryFactory(settings, api))
        {
            using var http = first.CreateClient(); await first.Services.GetRequiredService<Database>().Migrate();
            Assert.Equal(HttpStatusCode.Accepted, (await http.PostAsJsonAsync("/v1/auth/register", account, Json)).StatusCode);
            await Execute(first, "UPDATE account_email_outbox SET next_attempt_at=now() WHERE user_id=(SELECT id FROM app_user WHERE email=@email)", ("email", account.Email));
            Assert.True(await first.Dispatcher().DispatchOne()); Assert.Equal(1, api.Calls);
            var payload = (string)(await Scalar(first, "SELECT protected_payload FROM account_email_outbox WHERE delivery_mode='Resend' AND completed_at IS NULL ORDER BY created_at DESC LIMIT 1"))!;
            Assert.DoesNotContain(account.Email!, payload); Assert.DoesNotContain(Password, payload);
        }
        using var restarted = new DeliveryFactory(settings, api); using var again = restarted.CreateClient();
        await Execute(restarted, "UPDATE account_email_outbox SET next_attempt_at=now() WHERE user_id=(SELECT id FROM app_user WHERE email=@email)", ("email", account.Email));
        api.Fail = false;
        Assert.True(await restarted.Dispatcher().DispatchOne()); Assert.Equal(2, api.Calls);
        Assert.Equal(api.Idempotency[0], api.Idempotency[1]);
        Assert.False(await restarted.Dispatcher().DispatchOne());
    }

    [Fact]
    public async Task Expired_invalidated_and_disabled_messages_are_not_sent()
    {
        using var api = new FakeApi { Fail = false }; using var factory = new DeliveryFactory(Resend(), api);
        using var http = factory.CreateClient(); await factory.Services.GetRequiredService<Database>().Migrate();
        var account = Account(); await http.PostAsJsonAsync("/v1/auth/register", account, Json);
        await Execute(factory, "UPDATE account_email_outbox SET expires_at=now()-interval '1 second' WHERE user_id=(SELECT id FROM app_user WHERE email=@email)", ("email", account.Email));
        Assert.True(await factory.Dispatcher().DispatchOne()); Assert.Equal(0, api.Calls);
        var other = Account(); await http.PostAsJsonAsync("/v1/auth/register", other, Json);
        await Execute(factory, "UPDATE account_email_token SET consumed_at=now() WHERE user_id=(SELECT id FROM app_user WHERE email=@email)", ("email", other.Email));
        Assert.True(await factory.Dispatcher().DispatchOne()); Assert.Equal(0, api.Calls);
        var pending = Account(); await http.PostAsJsonAsync("/v1/auth/register", pending, Json);
        using var disabled = new DeliveryFactory(Resend(false), api); using var disabledHttp = disabled.CreateClient();
        Assert.False(await disabled.Dispatcher().DispatchOne());
        Assert.Equal(HttpStatusCode.ServiceUnavailable, (await disabledHttp.PostAsJsonAsync("/v1/auth/password/reset-request", new EmailRequestInput(pending.Email), Json)).StatusCode);
        Assert.Equal(0, api.Calls);
        await Execute(factory, "UPDATE account_email_outbox SET expires_at=now()-interval '1 second' WHERE user_id=(SELECT id FROM app_user WHERE email=@email)", ("email", pending.Email));
        Assert.True(await factory.Dispatcher().DispatchOne());
    }

    [Fact]
    public async Task Concurrent_dispatchers_send_a_queued_message_only_once_when_acknowledgement_is_received()
    {
        using var api = new FakeApi { Fail = false }; using var factory = new DeliveryFactory(Resend(), api);
        using var http = factory.CreateClient(); await factory.Services.GetRequiredService<Database>().Migrate();
        await http.PostAsJsonAsync("/v1/auth/register", Account(), Json);
        var results = await Task.WhenAll(factory.Dispatcher().DispatchOne(), factory.Dispatcher().DispatchOne());
        Assert.Single(results, result => result); Assert.Equal(1, api.Calls);
    }

    [Fact]
    public async Task Queue_storage_failure_rolls_back_account_and_proof_creation()
    {
        using var api = new FakeApi(); using var factory = new DeliveryFactory(Resend(), api);
        using var http = factory.CreateClient(); await factory.Services.GetRequiredService<Database>().Migrate();
        var account = Account();
        await Execute(factory, """
            CREATE FUNCTION delivery_test_failure() RETURNS trigger LANGUAGE plpgsql AS $$
            BEGIN IF EXISTS(SELECT 1 FROM app_user WHERE id=NEW.user_id AND email=TG_ARGV[0]) THEN RAISE EXCEPTION 'synthetic queue failure'; END IF; RETURN NEW; END $$;
            """);
        await Execute(factory, $"CREATE TRIGGER delivery_test_failure BEFORE INSERT ON account_email_outbox FOR EACH ROW EXECUTE FUNCTION delivery_test_failure('{account.Email}')");
        try
        {
            Assert.Equal(HttpStatusCode.ServiceUnavailable, (await http.PostAsJsonAsync("/v1/auth/register", account, Json)).StatusCode);
            await using var connection = await factory.Services.GetRequiredService<Database>().Open();
            await using var query = Database.Command(connection, "SELECT count(*) FROM app_user WHERE email=@email", ("email", account.Email));
            Assert.Equal(0L, await query.ExecuteScalarAsync()); Assert.Equal(0, api.Calls);
        }
        finally { await Execute(factory, "DROP TRIGGER delivery_test_failure ON account_email_outbox; DROP FUNCTION delivery_test_failure()"); }
    }

    [Fact]
    public void Invalid_transport_configuration_is_rejected_without_exposing_credentials()
    {
        foreach (var config in new[] {
            new EmailTransportSettings(),
            new EmailTransportSettings { From="noreply@test.test", SmtpHost="external.test", SmtpSecurity="None" },
            new EmailTransportSettings { From="noreply@test.test", SmtpHost="127.0.0.1", SmtpSecurity="None", SmtpUsername="user", SmtpPassword="synthetic" },
            new EmailTransportSettings { From="a@test.test\r\nBcc:b@test.test", SmtpHost="127.0.0.1" },
            new EmailTransportSettings { From="noreply@test.test", SmtpHost="127.0.0.1", SmtpUsername="user" }
        }) Assert.Throws<InvalidOperationException>(() => config.Validate("Smtp", true));
        Assert.Throws<InvalidOperationException>(() => Smtp().EmailTransport.Validate("Smtp", false));
        Assert.Throws<InvalidOperationException>(() => new EmailTransportSettings { From = "noreply@test.test" }.Validate("Resend", false));
        new EmailTransportSettings { From = "noreply@test.test", SmtpHost = "smtp.example.invalid", SmtpSecurity = "StartTls" }.Validate("Smtp", false);
    }
}
