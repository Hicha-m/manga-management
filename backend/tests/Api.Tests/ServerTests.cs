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
using Npgsql;
using Xunit;

namespace Api.Tests;

public sealed class Factory : WebApplicationFactory<Program>
{
    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Development");
        builder.ConfigureServices(services =>
        {
            services.RemoveAll<IGoogleIdentityVerifier>();
            services.AddSingleton<IGoogleIdentityVerifier, SyntheticGoogleVerifier>();
        });
    }
}

// Only installed in the test host, never accessible through runtime configuration.
public sealed class SyntheticGoogleVerifier : IGoogleIdentityVerifier
{
    public Task<GoogleIdentity> Verify(string token)
    {
        var parts = token.Split('|');
        if (parts.Length != 3) throw new ApiFailure(401, "INVALID_GOOGLE_TOKEN", "Invalid synthetic identity.");
        return Task.FromResult(new GoogleIdentity(parts[0], parts[1], parts[2]));
    }
}

public sealed class ServerTests : IDisposable
{
    private readonly Factory factory;
    private readonly HttpClient client;
    private static readonly JsonSerializerOptions Json = new() { PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower };
    private const string Password = "Test-only password 2026!";

    public ServerTests()
    {
        factory = new Factory();
        client = factory.CreateClient();
        factory.Services.GetRequiredService<Database>().Migrate().GetAwaiter().GetResult();
    }

    public void Dispose()
    {
        client.Dispose();
        factory.Dispose();
    }

    [Fact]
    public async Task Rate_limit_rejects_excess_requests_with_retry_header()
    {
        for (var i = 0; i < 60; i++)
            Assert.Equal(HttpStatusCode.OK, (await Get("/v1/capabilities")).StatusCode);
        var response = await Get("/v1/capabilities");
        Assert.Equal(HttpStatusCode.TooManyRequests, response.StatusCode);
        Assert.NotNull(response.Headers.RetryAfter);
    }

    private static PasswordInput Account(Guid? device = null, string? email = null) =>
        new(email ?? $"test-{Guid.NewGuid():N}@example.invalid", Password, device ?? Guid.NewGuid(), "Synthetic device", "WINDOWS");
    private async Task<HttpResponseMessage> Post(string path, object body) => await client.PostAsJsonAsync("/v1/" + path, body, Json);
    private async Task<TokenPair> Login(PasswordInput account)
    {
        var response = await Post("auth/login", account);
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<TokenPair>(Json))!;
    }
    private async Task<TokenPair> Register(PasswordInput account)
    {
        Assert.Equal(HttpStatusCode.Accepted, (await Post("auth/register", account)).StatusCode);
        return await Login(account);
    }
    private async Task<HttpResponseMessage> Get(string path, string? token = null)
    {
        using var request = new HttpRequestMessage(HttpMethod.Get, path);
        if (token is not null) request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        return await client.SendAsync(request);
    }
    private async Task Execute(string sql, params (string, object?)[] values)
    {
        await using var connection = await factory.Services.GetRequiredService<Database>().Open();
        await using var command = Database.Command(connection, sql, values);
        await command.ExecuteNonQueryAsync();
    }

    [Fact]
    public async Task Migration_is_repeatable_and_health_requires_real_database()
    {
        await factory.Services.GetRequiredService<Database>().Migrate();
        Assert.Equal(HttpStatusCode.OK, (await Get("/health/live")).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await Get("/health/ready")).StatusCode);
        var capabilities = JsonNode.Parse(await (await Get("/v1/capabilities")).Content.ReadAsStringAsync())!;
        Assert.False(capabilities["sync_enabled"]!.GetValue<bool>());
    }

    [Fact]
    public async Task Registration_is_generic_and_password_is_hashed()
    {
        var account = Account();
        var first = await Post("auth/register", account);
        var repeated = await Post("auth/register", account with { Password = "Different password 2026!" });
        Assert.Equal(HttpStatusCode.Accepted, first.StatusCode);
        Assert.Equal(await first.Content.ReadAsStringAsync(), await repeated.Content.ReadAsStringAsync());
        var tokens = await Login(account);
        await using var connection = await factory.Services.GetRequiredService<Database>().Open();
        await using var command = Database.Command(connection, "SELECT password_hash FROM app_user WHERE id=@id", ("id", tokens.UserId));
        var hash = (string)(await command.ExecuteScalarAsync())!;
        Assert.NotEqual(Password, hash);
        Assert.DoesNotContain(Password, hash);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Get("/v1/me")).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await Get("/v1/me", tokens.AccessToken)).StatusCode);
    }

    [Fact]
    public async Task Refresh_rotates_both_tokens_and_old_refresh_revokes_the_family()
    {
        var tokens = await Register(Account());
        var response = await Post("auth/refresh", new RefreshInput(tokens.RefreshToken));
        response.EnsureSuccessStatusCode();
        var rotated = (await response.Content.ReadFromJsonAsync<TokenPair>(Json))!;
        Assert.NotEqual(tokens.AccessToken, rotated.AccessToken);
        Assert.NotEqual(tokens.RefreshToken, rotated.RefreshToken);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Get("/v1/me", tokens.AccessToken)).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await Get("/v1/me", rotated.AccessToken)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Post("auth/refresh", new RefreshInput(tokens.RefreshToken))).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Get("/v1/me", rotated.AccessToken)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Post("auth/refresh", new RefreshInput(rotated.RefreshToken))).StatusCode);
    }

    [Fact]
    public async Task Concurrent_refresh_detects_reuse_instead_of_creating_two_sessions()
    {
        var tokens = await Register(Account());
        var results = await Task.WhenAll(Post("auth/refresh", new RefreshInput(tokens.RefreshToken)), Post("auth/refresh", new RefreshInput(tokens.RefreshToken)));
        Assert.Single(results, r => r.StatusCode == HttpStatusCode.OK);
        Assert.Single(results, r => r.StatusCode == HttpStatusCode.Unauthorized);
        var pair = (await results.Single(r => r.StatusCode == HttpStatusCode.OK).Content.ReadFromJsonAsync<TokenPair>(Json))!;
        Assert.Equal(HttpStatusCode.Unauthorized, (await Get("/v1/me", pair.AccessToken)).StatusCode);
    }

    [Fact]
    public async Task Accounts_are_isolated_and_device_revocation_invalidates_sessions()
    {
        var alice = await Register(Account());
        var bob = await Register(Account());
        var devices = JsonNode.Parse(await (await Get("/v1/devices", alice.AccessToken)).Content.ReadAsStringAsync())!;
        Assert.Single(devices["items"]!.AsArray());
        Assert.Equal(alice.DeviceId.ToString(), devices["items"]![0]!["id"]!.GetValue<string>());
        using var forbidden = new HttpRequestMessage(HttpMethod.Delete, $"/v1/devices/{alice.DeviceId}");
        forbidden.Headers.Authorization = new AuthenticationHeaderValue("Bearer", bob.AccessToken);
        Assert.Equal(HttpStatusCode.NotFound, (await client.SendAsync(forbidden)).StatusCode);
        using var own = new HttpRequestMessage(HttpMethod.Delete, $"/v1/devices/{alice.DeviceId}");
        own.Headers.Authorization = new AuthenticationHeaderValue("Bearer", alice.AccessToken);
        Assert.Equal(HttpStatusCode.NoContent, (await client.SendAsync(own)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Get("/v1/me", alice.AccessToken)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Post("auth/refresh", new RefreshInput(alice.RefreshToken))).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await Get("/v1/me", bob.AccessToken)).StatusCode);
    }

    [Fact]
    public async Task Logout_revokes_access_and_refresh()
    {
        var tokens = await Register(Account());
        using var request = new HttpRequestMessage(HttpMethod.Post, "/v1/auth/logout");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", tokens.AccessToken);
        Assert.Equal(HttpStatusCode.NoContent, (await client.SendAsync(request)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Get("/v1/me", tokens.AccessToken)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Post("auth/refresh", new RefreshInput(tokens.RefreshToken))).StatusCode);
    }

    [Fact]
    public async Task Expired_access_cannot_authenticate_but_refresh_can_renew()
    {
        var tokens = await Register(Account());
        await Execute("UPDATE auth_session SET access_expires_at=now()-interval '1 second' WHERE id=@id", ("id", tokens.SessionId));
        Assert.Equal(HttpStatusCode.Unauthorized, (await Get("/v1/me", tokens.AccessToken)).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await Post("auth/refresh", new RefreshInput(tokens.RefreshToken))).StatusCode);
    }

    [Fact]
    public async Task Expired_refresh_cannot_renew()
    {
        var tokens = await Register(Account());
        await Execute("UPDATE auth_session SET refresh_expires_at=now()-interval '1 second' WHERE id=@id", ("id", tokens.SessionId));
        Assert.Equal(HttpStatusCode.Unauthorized, (await Post("auth/refresh", new RefreshInput(tokens.RefreshToken))).StatusCode);
    }

    [Fact]
    public async Task Repeated_password_failures_lock_account_across_sessions()
    {
        var account = Account();
        await Post("auth/register", account);
        for (var i = 0; i < 5; i++)
            Assert.Equal(HttpStatusCode.Unauthorized, (await Post("auth/login", account with { Password = "Incorrect password 2026!" })).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Post("auth/login", account)).StatusCode);
        await Execute("UPDATE app_user SET locked_until=now()-interval '1 second' WHERE normalized_email=@email", ("email", account.Email!.ToUpperInvariant()));
        Assert.Equal(HttpStatusCode.OK, (await Post("auth/login", account)).StatusCode);
    }

    private async Task<(Guid Id, string Nonce)> Challenge()
    {
        var response = await Post("auth/google/challenge", new { });
        response.EnsureSuccessStatusCode();
        var body = JsonNode.Parse(await response.Content.ReadAsStringAsync())!;
        return (Guid.Parse(body["challenge_id"]!.GetValue<string>()), body["nonce"]!.GetValue<string>());
    }

    [Fact]
    public async Task Google_verified_identity_uses_single_use_nonce_and_does_not_auto_link_email()
    {
        var account = Account();
        var challenge = await Challenge();
        var input = new GoogleInput($"subject-{Guid.NewGuid()}|{account.Email}|{challenge.Nonce}", challenge.Id, account.DeviceId, account.DeviceName, account.Platform);
        var response = await Post("auth/google", input);
        response.EnsureSuccessStatusCode();
        var tokens = (await response.Content.ReadFromJsonAsync<TokenPair>(Json))!;
        Assert.Equal(HttpStatusCode.OK, (await Get("/v1/me", tokens.AccessToken)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Post("auth/google", input)).StatusCode);
        var existing = Account();
        await Register(existing);
        challenge = await Challenge();
        var conflict = input with { IdToken = $"different-subject|{existing.Email}|{challenge.Nonce}", ChallengeId = challenge.Id };
        Assert.Equal(HttpStatusCode.Conflict, (await Post("auth/google", conflict)).StatusCode);
    }

    [Fact]
    public async Task Google_rejects_wrong_or_expired_challenge()
    {
        var account = Account();
        var challenge = await Challenge();
        var input = new GoogleInput($"subject|{account.Email}|wrong-nonce", challenge.Id, account.DeviceId, account.DeviceName, account.Platform);
        Assert.Equal(HttpStatusCode.Unauthorized, (await Post("auth/google", input)).StatusCode);
        await Execute("UPDATE google_challenge SET expires_at=now()-interval '1 second' WHERE id=@id", ("id", challenge.Id));
        Assert.Equal(HttpStatusCode.Unauthorized, (await Post("auth/google", input with { IdToken = $"subject|{account.Email}|{challenge.Nonce}" })).StatusCode);
    }

    [Fact]
    public async Task Real_Google_verifier_rejects_malformed_and_disabled_tokens()
    {
        var verifier = new GoogleIdentityVerifier(new IdentitySettings { GoogleClientIds = ["synthetic.apps.googleusercontent.com"] });
        var error = await Assert.ThrowsAsync<ApiFailure>(() => verifier.Verify("malformed"));
        Assert.Equal(401, error.Status);
        error = await Assert.ThrowsAsync<ApiFailure>(() => new GoogleIdentityVerifier(new()).Verify("malformed"));
        Assert.Equal("GOOGLE_NOT_CONFIGURED", error.Code);
    }

    [Fact]
    public async Task Invalid_payload_and_unknown_fields_are_rejected_with_safe_errors()
    {
        var response = await Post("auth/register", new { email = "invalid", password = "short" });
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var body = JsonNode.Parse(await response.Content.ReadAsStringAsync())!;
        Assert.NotNull(body["error"]!["request_id"]);
        response = await Post("auth/refresh", new { refresh_token = "x", user_id = Guid.NewGuid() });
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        using var large = new StringContent(new string('a', 40000), System.Text.Encoding.UTF8, "application/json");
        Assert.Equal(HttpStatusCode.RequestEntityTooLarge, (await client.PostAsync("/v1/auth/login", large)).StatusCode);
    }

    [Fact]
    public async Task Sessions_survive_a_new_host_and_database_contains_only_token_hashes()
    {
        var pair = await Register(Account());
        using var restarted = new Factory();
        using var otherClient = restarted.CreateClient();
        using var request = new HttpRequestMessage(HttpMethod.Get, "/v1/me");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", pair.AccessToken);
        Assert.Equal(HttpStatusCode.OK, (await otherClient.SendAsync(request)).StatusCode);
        await using var connection = await factory.Services.GetRequiredService<Database>().Open();
        await using var command = Database.Command(connection,
            "SELECT access_hash FROM auth_session WHERE id=@id", ("id", pair.SessionId));
        var expected = Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(pair.AccessToken)));
        Assert.Equal(expected, await command.ExecuteScalarAsync());
        await using var refresh = Database.Command(connection,
            "SELECT token_hash FROM auth_refresh_token WHERE session_id=@id", ("id", pair.SessionId));
        expected = Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(System.Text.Encoding.UTF8.GetBytes(pair.RefreshToken)));
        Assert.Equal(expected, await refresh.ExecuteScalarAsync());
    }

    [Fact]
    public async Task Device_pages_are_bounded_and_do_not_repeat_items()
    {
        var pair = await Register(Account());
        await Execute("INSERT INTO device(user_id,id,name,platform) SELECT @user,gen_random_uuid(),'Synthetic','ANDROID' FROM generate_series(1,60)", ("user", pair.UserId));
        var page = JsonNode.Parse(await (await Get("/v1/devices", pair.AccessToken)).Content.ReadAsStringAsync())!;
        Assert.Equal(50, page["items"]!.AsArray().Count);
        var cursor = page["next_cursor"]!.GetValue<string>();
        var next = JsonNode.Parse(await (await Get("/v1/devices?after=" + cursor, pair.AccessToken)).Content.ReadAsStringAsync())!;
        Assert.Equal(11, next["items"]!.AsArray().Count);
        Assert.Null(next["next_cursor"]);
        var ids = page["items"]!.AsArray().Select(x => x!["id"]!.GetValue<string>()).ToHashSet();
        Assert.All(next["items"]!.AsArray(), x => Assert.DoesNotContain(x!["id"]!.GetValue<string>(), ids));
    }

    [Fact]
    public async Task Routing_errors_use_the_common_error_envelope()
    {
        var response = await Get("/v1/auth/register");
        Assert.Equal(HttpStatusCode.MethodNotAllowed, response.StatusCode);
        var body = JsonNode.Parse(await response.Content.ReadAsStringAsync())!;
        Assert.Equal("METHOD_NOT_ALLOWED", body["error"]!["code"]!.GetValue<string>());
        Assert.Equal(HttpStatusCode.NotFound, (await Get("/v1/not-an-endpoint")).StatusCode);
    }

    [Fact]
    public void Production_rejects_development_auth_and_missing_credentials()
    {
        var config = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["Identity:AllowUnverifiedEmail"] = "true"
        }).Build();
        Assert.Throws<InvalidOperationException>(() => IdentitySettings.Load(config, false));
        Assert.Throws<InvalidOperationException>(() => IdentitySettings.Load(new ConfigurationBuilder().Build(), true));
        Assert.Throws<InvalidOperationException>(() => IdentitySettings.Load(new ConfigurationBuilder().Build(), false));
        var insecureDatabase = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["ConnectionStrings:Database"] = "Host=localhost;Database=synthetic;Username=synthetic;Password=synthetic;SSL Mode=Disable"
        }).Build();
        Assert.Throws<InvalidOperationException>(() => IdentitySettings.Load(insecureDatabase, false));
    }

    [Fact]
    public async Task Auth_responses_match_the_published_OpenAPI_schemas()
    {
        var pair = await Register(Account());
        var specification = JsonNode.Parse(File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "contracts", "openapi.json")))!;
        var schema = JsonSchema.FromText(specification["components"]!["schemas"]!["TokenPair"]!.ToJsonString());
        Assert.True(schema.Evaluate(JsonSerializer.SerializeToNode(pair, Json), new EvaluationOptions { RequireFormatValidation = true }).IsValid);
        schema = JsonSchema.FromText(specification["components"]!["schemas"]!["Me"]!.ToJsonString());
        var me = JsonNode.Parse(await (await Get("/v1/me", pair.AccessToken)).Content.ReadAsStringAsync());
        Assert.True(schema.Evaluate(me, new EvaluationOptions { RequireFormatValidation = true }).IsValid);
    }

    [Fact]
    public void Sync_contract_accepts_fixture_and_rejects_missing_date_or_negative_progress()
    {
        var root = Path.Combine(AppContext.BaseDirectory, "contracts");
        var schema = JsonSchema.FromFile(Path.Combine(root, "sync-push-v1.schema.json"));
        var fixture = JsonNode.Parse(File.ReadAllText(Path.Combine(root, "fixtures", "sync-push-v1.json")))!;
        Assert.True(schema.Evaluate(fixture, new EvaluationOptions { RequireFormatValidation = true }).IsValid);
        fixture["operations"]![0]!.AsObject().Remove("client_modified_at");
        Assert.False(schema.Evaluate(fixture).IsValid);
        fixture = JsonNode.Parse(File.ReadAllText(Path.Combine(root, "fixtures", "sync-push-v1.json")))!;
        fixture["operations"]![0]!["payload"]!["value"] = "-1";
        Assert.False(schema.Evaluate(fixture).IsValid);
    }
}
