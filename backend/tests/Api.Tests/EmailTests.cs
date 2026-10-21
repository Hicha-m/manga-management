using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Nodes;
using Json.Schema;
using MangaManagement.Contracts;
using MangaManagement.Identity;
using MangaManagement.Persistence;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Xunit;

namespace Api.Tests;

public sealed class EmailFactory : WebApplicationFactory<Program>
{
    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Development");
        builder.ConfigureServices(services =>
        {
            services.RemoveAll<IdentitySettings>();
            services.AddSingleton(new IdentitySettings { AllowUnverifiedEmail = false, EmailDelivery = "LocalMailbox" });
        });
    }
}

public sealed class EmailTests : IDisposable
{
    private readonly EmailFactory factory = new();
    private readonly HttpClient client;
    private static readonly JsonSerializerOptions Json = new() { PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower };
    private const string PendingPassword = "Initial pending password 2026!";
    private const string OwnerPassword = "Mailbox owner password 2026!";
    private const string NewPassword = "Recovered password 2026!";
    public EmailTests()
    {
        client = factory.CreateClient();
        factory.Services.GetRequiredService<Database>().Migrate().GetAwaiter().GetResult();
    }
    public void Dispose() { client.Dispose(); factory.Dispose(); }
    private static PasswordInput Account() => new($"email-{Guid.NewGuid():N}@example.invalid", PendingPassword, Guid.NewGuid(), "Synthetic email device", "WINDOWS");
    private Task<HttpResponseMessage> Post(string path, object input) => client.PostAsJsonAsync("/v1/auth/" + path, input, Json);
    private async Task Execute(string sql, params (string, object?)[] values)
    {
        await using var connection = await factory.Services.GetRequiredService<Database>().Open();
        await using var command = Database.Command(connection, sql, values);
        await command.ExecuteNonQueryAsync();
    }
    private async Task<object?> Scalar(string sql, params (string, object?)[] values)
    {
        await using var connection = await factory.Services.GetRequiredService<Database>().Open();
        await using var command = Database.Command(connection, sql, values);
        return await command.ExecuteScalarAsync();
    }
    private async Task<AccountEmailMessage> Message(PasswordInput account, string purpose) =>
        (await factory.Services.GetRequiredService<AccountEmailQueue>().Read()).First(m => m.Recipient == account.Email && m.Purpose == purpose);
    private async Task<AccountEmailMessage> Signup(PasswordInput account)
    {
        Assert.Equal(HttpStatusCode.Accepted, (await Post("register", account)).StatusCode);
        return await Message(account, AccountEmailService.ConfirmPurpose);
    }
    private async Task<PasswordInput> Verified(PasswordInput? account = null)
    {
        account ??= Account();
        var mail = await Signup(account);
        Assert.Equal(HttpStatusCode.NoContent, (await Post("email/confirm", new EmailProofInput(account.Email, mail.Code, OwnerPassword))).StatusCode);
        return account with { Password = OwnerPassword };
    }
    private async Task<TokenPair> Login(PasswordInput account)
    {
        var response = await Post("login", account);
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<TokenPair>(Json))!;
    }
    private async Task<HttpStatusCode> Me(string token)
    {
        using var request = new HttpRequestMessage(HttpMethod.Get, "/v1/me");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return (await client.SendAsync(request)).StatusCode;
    }
    private async Task AllowResend(PasswordInput account, string purpose) => await Execute(
        "UPDATE account_email_request SET last_issued_at=now()-interval '61 seconds' WHERE email_hash=@email AND purpose=@purpose",
        ("email", Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(account.Email!.ToUpperInvariant())))), ("purpose", purpose));

    [Fact]
    public async Task Confirmation_requires_email_proof_and_the_owner_chooses_the_final_password()
    {
        var account = Account();
        var mail = await Signup(account);
        Assert.Matches("^[0-9]{6}$", mail.Code!);
        Assert.InRange(mail.ExpiresAt!.Value, DateTimeOffset.UtcNow.AddMinutes(9), DateTimeOffset.UtcNow.AddMinutes(10));
        Assert.Equal(HttpStatusCode.Unauthorized, (await Post("login", account)).StatusCode);
        Assert.Equal(HttpStatusCode.NoContent, (await Post("email/confirm", new EmailProofInput(account.Email, mail.Code, OwnerPassword))).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Post("login", account)).StatusCode);
        await Login(account with { Password = OwnerPassword });
        Assert.Equal(HttpStatusCode.BadRequest, (await Post("email/confirm", new EmailProofInput(account.Email, mail.Code, OwnerPassword))).StatusCode);
        Assert.Equal(1L, await Scalar("SELECT credential_version FROM app_user WHERE email=@email", ("email", account.Email)));
    }

    [Fact]
    public async Task Proofs_are_bound_to_address_purpose_expiry_and_latest_request()
    {
        var a = Account(); var b = Account();
        var first = await Signup(a); var other = await Signup(b);
        Assert.Equal(HttpStatusCode.BadRequest, (await Post("email/confirm", new EmailProofInput(b.Email, first.Code, OwnerPassword))).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await Post("password/reset", new EmailProofInput(a.Email, first.Code, OwnerPassword))).StatusCode);
        await AllowResend(a, AccountEmailService.ConfirmPurpose);
        Assert.Equal(HttpStatusCode.Accepted, (await Post("email/confirmation-request", new EmailRequestInput(a.Email))).StatusCode);
        Assert.Equal(2L, await Scalar("SELECT count(*) FROM local_account_mail WHERE user_id=(SELECT id FROM app_user WHERE email=@email)", ("email", a.Email)));
        var latest = await Message(a, AccountEmailService.ConfirmPurpose);
        Assert.NotEqual(first.Code, latest.Code);
        Assert.Equal(HttpStatusCode.BadRequest, (await Post("email/confirm", new EmailProofInput(a.Email, first.Code, OwnerPassword))).StatusCode);
        await Execute("UPDATE account_email_token SET expires_at=now()-interval '1 second' WHERE user_id=(SELECT id FROM app_user WHERE email=@email)", ("email", a.Email));
        Assert.Equal(HttpStatusCode.BadRequest, (await Post("email/confirm", new EmailProofInput(a.Email, latest.Code, OwnerPassword))).StatusCode);
        Assert.Equal(HttpStatusCode.NoContent, (await Post("email/confirm", new EmailProofInput(b.Email, other.Code, OwnerPassword))).StatusCode);
    }

    [Fact]
    public async Task Request_responses_are_generic_and_throttling_does_not_lock_or_modify_an_account()
    {
        var account = await Verified();
        var known = await Post("password/reset-request", new EmailRequestInput(account.Email));
        var unknown = await Post("password/reset-request", new EmailRequestInput($"missing-{Guid.NewGuid():N}@example.invalid"));
        var repeated = await Post("password/reset-request", new EmailRequestInput(account.Email));
        Assert.Equal(HttpStatusCode.Accepted, known.StatusCode); Assert.Equal(known.StatusCode, unknown.StatusCode); Assert.Equal(known.StatusCode, repeated.StatusCode);
        Assert.Equal(await known.Content.ReadAsStringAsync(), await unknown.Content.ReadAsStringAsync());
        Assert.Equal(await known.Content.ReadAsStringAsync(), await repeated.Content.ReadAsStringAsync());
        Assert.Single((await factory.Services.GetRequiredService<AccountEmailQueue>().Read()), m => m.Recipient == account.Email && m.Purpose == AccountEmailService.ResetPurpose);
        await Login(account);
        Assert.Equal(0, await Scalar("SELECT failed_attempts FROM app_user WHERE email=@email", ("email", account.Email)));
    }

    [Fact]
    public async Task Resend_is_bounded_to_five_per_hour_and_does_not_invalidate_the_last_delivered_code_when_throttled()
    {
        var account = Account(); await Signup(account);
        for (var i = 0; i < 5; i++)
        {
            await AllowResend(account, AccountEmailService.ConfirmPurpose);
            Assert.Equal(HttpStatusCode.Accepted, (await Post("email/confirmation-request", new EmailRequestInput(account.Email))).StatusCode);
        }
        var messages = (await factory.Services.GetRequiredService<AccountEmailQueue>().Read()).Where(m => m.Recipient == account.Email).ToList();
        Assert.Equal(5, messages.Count);
        Assert.Equal(HttpStatusCode.NoContent, (await Post("email/confirm", new EmailProofInput(account.Email, messages.First().Code, OwnerPassword))).StatusCode);
    }

    [Fact]
    public async Task Reset_revokes_all_old_access_and_refresh_tokens_and_does_not_log_in_automatically()
    {
        var account = await Verified();
        var a = await Login(account); var b = await Login(account with { DeviceId = Guid.NewGuid() });
        await Post("password/reset-request", new EmailRequestInput(account.Email));
        var mail = await Message(account, AccountEmailService.ResetPurpose);
        Assert.True(mail.ExpiresAt < DateTimeOffset.UtcNow.AddMinutes(11));
        Assert.Equal(HttpStatusCode.NoContent, (await Post("password/reset", new EmailProofInput(account.Email, mail.Code, NewPassword))).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, await Me(a.AccessToken)); Assert.Equal(HttpStatusCode.Unauthorized, await Me(b.AccessToken));
        Assert.Equal(HttpStatusCode.Unauthorized, (await Post("refresh", new RefreshInput(a.RefreshToken))).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Post("login", account)).StatusCode);
        await Login(account with { Password = NewPassword });
        Assert.Equal(HttpStatusCode.BadRequest, (await Post("password/reset", new EmailProofInput(account.Email, mail.Code, NewPassword))).StatusCode);
        var notice = await Message(account, "PASSWORD_CHANGED"); Assert.Null(notice.Code); Assert.DoesNotContain(NewPassword, notice.Message);
    }

    [Fact]
    public async Task Concurrent_consumption_accepts_exactly_one_reset_and_a_racing_refresh_cannot_keep_a_session()
    {
        var account = await Verified(); var pair = await Login(account);
        await Post("password/reset-request", new EmailRequestInput(account.Email));
        var mail = await Message(account, AccountEmailService.ResetPurpose);
        var input = new EmailProofInput(account.Email, mail.Code, NewPassword);
        var tasks = new[] { Post("password/reset", input), Post("password/reset", input), Post("refresh", new RefreshInput(pair.RefreshToken)) };
        var responses = await Task.WhenAll(tasks);
        Assert.Single(responses.Take(2), r => r.StatusCode == HttpStatusCode.NoContent);
        Assert.Single(responses.Take(2), r => r.StatusCode == HttpStatusCode.BadRequest);
        if (responses[2].IsSuccessStatusCode)
        {
            var refreshed = (await responses[2].Content.ReadFromJsonAsync<TokenPair>(Json))!;
            Assert.Equal(HttpStatusCode.Unauthorized, await Me(refreshed.AccessToken));
        }
        else Assert.Equal(HttpStatusCode.Unauthorized, responses[2].StatusCode);
    }

    [Fact]
    public async Task Mailbox_failure_rolls_back_password_change_proof_consumption_and_session_revocation()
    {
        var account = await Verified(); var pair = await Login(account);
        await Post("password/reset-request", new EmailRequestInput(account.Email));
        var mail = await Message(account, AccountEmailService.ResetPurpose);
        // Restrict the synthetic failure to this account; other classes may run concurrently.
        await Execute("""
            CREATE FUNCTION email_test_failure() RETURNS trigger LANGUAGE plpgsql AS $$
            BEGIN IF NEW.user_id::text = TG_ARGV[0] THEN RAISE EXCEPTION 'synthetic storage failure'; END IF; RETURN NEW; END $$;
            """);
        var user = (Guid)(await Scalar("SELECT id FROM app_user WHERE email=@email", ("email", account.Email)))!;
        await Execute($"CREATE TRIGGER email_test_failure BEFORE INSERT ON local_account_mail FOR EACH ROW EXECUTE FUNCTION email_test_failure('{user:D}')");
        try
        {
            Assert.Equal(HttpStatusCode.ServiceUnavailable, (await Post("password/reset", new EmailProofInput(account.Email, mail.Code, NewPassword))).StatusCode);
            Assert.Equal(HttpStatusCode.OK, await Me(pair.AccessToken));
            await Login(account);
        }
        finally { await Execute("DROP TRIGGER email_test_failure ON local_account_mail; DROP FUNCTION email_test_failure()"); }
        Assert.Equal(HttpStatusCode.NoContent, (await Post("password/reset", new EmailProofInput(account.Email, mail.Code, NewPassword))).StatusCode);
    }

    [Fact]
    public async Task Unknown_pending_and_Google_only_accounts_do_not_gain_a_password_through_reset()
    {
        var pending = Account(); await Signup(pending);
        var google = Account();
        await Execute("INSERT INTO app_user(id,email,normalized_email,google_subject,email_verified) VALUES(@id,@email,@normalized,@sub,true)",
            ("id", Guid.NewGuid()), ("email", google.Email), ("normalized", google.Email!.ToUpperInvariant()), ("sub", Guid.NewGuid().ToString()));
        foreach (var account in new[] { pending, google })
        {
            Assert.Equal(HttpStatusCode.Accepted, (await Post("password/reset-request", new EmailRequestInput(account.Email))).StatusCode);
            Assert.DoesNotContain((await factory.Services.GetRequiredService<AccountEmailQueue>().Read()), m => m.Recipient == account.Email && m.Purpose == AccountEmailService.ResetPurpose);
        }
        Assert.Equal(DBNull.Value, await Scalar("SELECT password_hash FROM app_user WHERE email=@email", ("email", google.Email)));
    }

    [Fact]
    public async Task Codes_and_mail_content_are_protected_in_storage_and_absent_from_API_responses()
    {
        var account = Account(); var mail = await Signup(account);
        var payload = (string)(await Scalar("SELECT protected_payload FROM local_account_mail WHERE user_id=(SELECT id FROM app_user WHERE email=@email) ORDER BY created_at DESC LIMIT 1", ("email", account.Email)))!;
        Assert.DoesNotContain(mail.Code!, payload); Assert.DoesNotContain(account.Email!, payload); Assert.DoesNotContain(PendingPassword, payload);
        var tokenHash = (string)(await Scalar("SELECT token_hash FROM account_email_token WHERE user_id=(SELECT id FROM app_user WHERE email=@email)", ("email", account.Email)))!;
        Assert.Equal(64, tokenHash.Length); Assert.NotEqual(mail.Code, tokenHash);
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync("/v1/local-mailbox")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync("/v1/auth/local-mailbox")).StatusCode);
        var duplicate = await Post("register", account with { Password = NewPassword });
        var body = await duplicate.Content.ReadAsStringAsync(); Assert.DoesNotContain(mail.Code!, body);
        Assert.Equal(HttpStatusCode.Accepted, duplicate.StatusCode);
        using var restarted = new EmailFactory();
        restarted.CreateClient().Dispose();
        Assert.Contains(await restarted.Services.GetRequiredService<AccountEmailQueue>().Read(), m => m.Code == mail.Code);
    }

    [Fact]
    public async Task Email_contracts_match_responses_and_duplicate_verified_signup_preserves_credentials()
    {
        var specification = JsonNode.Parse(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "contracts", "openapi.json")))!;
        void Matches(string name, JsonNode? value) => Assert.True(JsonSchema.FromText(specification["components"]!["schemas"]![name]!.ToJsonString()).Evaluate(value, new EvaluationOptions { RequireFormatValidation = true }).IsValid);
        var account = Account();
        var response = await Post("register", account);
        var registered = JsonNode.Parse(await response.Content.ReadAsStringAsync());
        Matches("RegistrationAccepted", registered);
        Assert.True(registered!["verification_required"]!.GetValue<bool>());
        Assert.Equal("local_mailbox", registered["delivery_mode"]!.GetValue<string>());
        var capabilities = JsonNode.Parse(await client.GetStringAsync("/v1/capabilities"));
        Matches("Capabilities", capabilities);
        Assert.True(capabilities!["email_actions_enabled"]!.GetValue<bool>());
        var proof = new EmailProofInput(account.Email, (await Message(account, AccountEmailService.ConfirmPurpose)).Code, OwnerPassword);
        Matches("EmailProofInput", JsonSerializer.SerializeToNode(proof, Json));
        Assert.Equal(HttpStatusCode.NoContent, (await Post("email/confirm", proof)).StatusCode);
        await AllowResend(account, AccountEmailService.ConfirmPurpose);
        var count = await Scalar("SELECT count(*) FROM local_account_mail WHERE user_id=(SELECT id FROM app_user WHERE email=@email)", ("email", account.Email));
        Assert.Equal(HttpStatusCode.Accepted, (await Post("register", account with { Password = NewPassword })).StatusCode);
        Assert.Equal(count, await Scalar("SELECT count(*) FROM local_account_mail WHERE user_id=(SELECT id FROM app_user WHERE email=@email)", ("email", account.Email)));
        await Login(account with { Password = OwnerPassword });
        Assert.Equal(HttpStatusCode.Unauthorized, (await Post("login", account with { Password = NewPassword })).StatusCode);
        response = await Post("password/reset-request", new EmailRequestInput(account.Email));
        Matches("Accepted", JsonNode.Parse(await response.Content.ReadAsStringAsync()));
    }

    [Fact]
    public async Task Five_wrong_codes_invalidate_the_proof_and_resend_is_required()
    {
        var account = Account(); var mail = await Signup(account);
        var wrong = mail.Code == "000000" ? "000001" : "000000";
        for (var attempt = 0; attempt < 5; attempt++)
            Assert.Equal(HttpStatusCode.BadRequest, (await Post("email/confirm", new EmailProofInput(account.Email, wrong, OwnerPassword))).StatusCode);
        Assert.Equal(5, await Scalar("SELECT failed_attempts FROM account_email_token WHERE user_id=(SELECT id FROM app_user WHERE email=@email)", ("email", account.Email)));
        Assert.Equal(HttpStatusCode.BadRequest, (await Post("email/confirm", new EmailProofInput(account.Email, mail.Code, OwnerPassword))).StatusCode);
        await AllowResend(account, AccountEmailService.ConfirmPurpose);
        await Post("email/confirmation-request", new EmailRequestInput(account.Email));
        var fresh = await Message(account, AccountEmailService.ConfirmPurpose);
        Assert.Equal(HttpStatusCode.NoContent, (await Post("email/confirm", new EmailProofInput(account.Email, fresh.Code, OwnerPassword))).StatusCode);
    }

    [Fact]
    public async Task Concurrent_wrong_codes_cannot_exceed_the_five_attempt_budget()
    {
        var account = Account(); var mail = await Signup(account);
        var wrong = mail.Code == "000000" ? "000001" : "000000";
        var responses = await Task.WhenAll(Enumerable.Range(0, 6).Select(_ => Post("email/confirm", new EmailProofInput(account.Email, wrong, OwnerPassword))));
        Assert.All(responses, response => Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode));
        Assert.Equal(5, await Scalar("SELECT failed_attempts FROM account_email_token WHERE user_id=(SELECT id FROM app_user WHERE email=@email)", ("email", account.Email)));
        Assert.Equal(HttpStatusCode.BadRequest, (await Post("email/confirm", new EmailProofInput(account.Email, mail.Code, OwnerPassword))).StatusCode);
    }

    [Fact]
    public async Task Email_IP_quota_is_shared_between_addresses_and_cannot_be_bypassed_with_forwarded_headers()
    {
        for (var i = 0; i < 20; i++)
        {
            client.DefaultRequestHeaders.Remove("X-Forwarded-For");
            client.DefaultRequestHeaders.Add("X-Forwarded-For", $"192.0.2.{i + 1}");
            Assert.Equal(HttpStatusCode.Accepted, (await Post("password/reset-request", new EmailRequestInput(Account().Email))).StatusCode);
        }
        var limited = await Post("email/confirmation-request", new EmailRequestInput(Account().Email));
        Assert.Equal(HttpStatusCode.TooManyRequests, limited.StatusCode);
        Assert.NotNull(limited.Headers.RetryAfter);
    }

    [Fact]
    public async Task Default_server_does_not_send_codes()
    {
        using var ordinary = new WebApplicationFactory<Program>();
        using var http = ordinary.CreateClient();
        var response = await http.PostAsJsonAsync("/v1/auth/password/reset-request", new EmailRequestInput(Account().Email), Json);
        Assert.Equal(HttpStatusCode.ServiceUnavailable, response.StatusCode);
        Assert.Contains("EMAIL_DELIVERY_DISABLED", await response.Content.ReadAsStringAsync());
    }

    [Fact]
    public void Production_and_unknown_delivery_configuration_cannot_enable_a_local_mailbox()
    {
        foreach (var mode in new[] { "LocalMailbox", "SMTP", "https://arbitrary-mail-sender" })
        {
            var config = new Microsoft.Extensions.Configuration.ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?> { ["Identity:EmailDelivery"] = mode }).Build();
            Assert.Throws<InvalidOperationException>(() => IdentitySettings.Load(config, false));
        }
    }
}
