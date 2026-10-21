using System.Diagnostics;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Nodes;
using MangaManagement.Contracts;
using MangaManagement.Persistence;
using MangaManagement.Synchronization;
using Microsoft.Extensions.DependencyInjection;
using Xunit;

namespace Api.Tests;

public sealed class SyncTests : IDisposable
{
    private readonly Factory factory = new();
    private readonly HttpClient client;
    private static readonly JsonSerializerOptions Json = new() { PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower };
    private static readonly DateTimeOffset Epoch = new(2026, 1, 1, 0, 0, 0, TimeSpan.Zero);
    public SyncTests()
    {
        client = factory.CreateClient();
        factory.Services.GetRequiredService<Database>().Migrate().GetAwaiter().GetResult();
    }
    public void Dispose() { client.Dispose(); factory.Dispose(); }
    private async Task<TokenPair> Login(PasswordInput? account = null)
    {
        account ??= new($"sync-{Guid.NewGuid():N}@example.invalid", "Synthetic password 2026!", Guid.NewGuid(), "Test PC", "WINDOWS");
        (await client.PostAsJsonAsync("/v1/auth/register", account, Json)).EnsureSuccessStatusCode();
        var response = await client.PostAsJsonAsync("/v1/auth/login", account, Json);
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<TokenPair>(Json))!;
    }
    private async Task<(TokenPair A, TokenPair B)> TwoDevices()
    {
        var account = new PasswordInput($"two-{Guid.NewGuid():N}@example.invalid", "Synthetic password 2026!", Guid.NewGuid(), "PC", "WINDOWS");
        var a = await Login(account);
        return (a, await Login(account with { DeviceId = Guid.NewGuid(), Platform = "ANDROID", DeviceName = "Phone" }));
    }
    private async Task<HttpResponseMessage> Request(TokenPair account, HttpMethod method, string path, object? body = null)
    {
        using var request = new HttpRequestMessage(method, "/v1/" + path);
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", account.AccessToken);
        if (body is not null) request.Content = JsonContent.Create(body, options: Json);
        return await client.SendAsync(request);
    }
    private async Task<JsonNode> Get(TokenPair account, string path)
    {
        var response = await Request(account, HttpMethod.Get, path);
        response.EnsureSuccessStatusCode();
        return JsonNode.Parse(await response.Content.ReadAsStringAsync())!;
    }
    private async Task<JsonNode> Push(TokenPair account, params SyncOperation[] operations)
    {
        var response = await Request(account, HttpMethod.Post, "sync/push", new PushInput(account.DeviceId, 1, operations));
        response.EnsureSuccessStatusCode();
        return JsonNode.Parse(await response.Content.ReadAsStringAsync())!["results"]!;
    }
    private static SyncOperation Create(Guid id, long seq = 1) => new(Guid.NewGuid(), seq.ToString(), id, "CREATE_ENTRY", null, Epoch,
        new JsonObject { ["title"] = "Synthetic manga", ["type"] = "MANGA", ["status"] = "READING", ["progress"] = "80" });
    private static SyncOperation Update(Guid id, long seq, string progress, int seconds, Guid? operation = null) =>
        new(operation ?? Guid.NewGuid(), seq.ToString(), id, "UPDATE_ENTRY", "1", Epoch.AddSeconds(seconds), new JsonObject { ["progress"] = progress });

    [Fact]
    public async Task Later_modification_wins_even_when_older_value_arrives_last_and_is_larger()
    {
        var (a, b) = await TwoDevices();
        var id = Guid.NewGuid();
        await Push(a, Create(id));
        await Push(a, Update(id, 2, "20", 20));
        var result = await Push(b, Update(id, 1, "90", 10));
        Assert.Equal("IGNORED_OLDER", result[0]!["status"]!.GetValue<string>());
        Assert.Equal("20", result[0]!["projection"]!["progress"]!.GetValue<string>());
        var history = await Get(a, $"library/entries/{id}/history");
        Assert.Equal(3, history["items"]!.AsArray().Count);
        Assert.Equal("90", history["items"]![0]!["candidate"]!["progress"]!.GetValue<string>());
    }

    [Fact]
    public async Task Retries_are_idempotent_and_payload_reuse_is_not_accepted()
    {
        var a = await Login();
        var operation = Create(Guid.NewGuid());
        var first = await Push(a, operation);
        var retry = await Push(a, operation);
        Assert.True(JsonNode.DeepEquals(first, retry));
        var changed = operation with { Payload = new JsonObject { ["progress"] = "2" } };
        var mismatch = await Push(a, changed);
        Assert.Equal("IDEMPOTENCY_MISMATCH", mismatch[0]!["code"]!.GetValue<string>());
        var feed = await Get(a, "sync/pull");
        Assert.Single(feed["events"]!.AsArray());
    }

    [Fact]
    public async Task Disjoint_fields_merge_without_reasserting_stale_progress()
    {
        var (a, b) = await TwoDevices();
        var id = Guid.NewGuid();
        await Push(a, Create(id));
        await Push(a, Update(id, 2, "20", 20));
        var status = Update(id, 1, "1", 10) with { Payload = new JsonObject { ["status"] = "PAUSED" } };
        var result = await Push(b, status);
        Assert.Equal("20", result[0]!["projection"]!["progress"]!.GetValue<string>());
        Assert.Equal("PAUSED", result[0]!["projection"]!["status"]!.GetValue<string>());
    }

    [Fact]
    public async Task Sequence_gaps_do_not_consume_commands_and_invalid_values_have_durable_receipts()
    {
        var a = await Login();
        var id = Guid.NewGuid();
        var gap = await Push(a, Update(id, 2, "20", 2));
        Assert.Equal("SEQUENCE_GAP", gap[0]!["code"]!.GetValue<string>());
        await Push(a, Create(id));
        var invalid = Update(id, 2, "-1", 2);
        Assert.Equal("REJECTED", (await Push(a, invalid))[0]!["status"]!.GetValue<string>());
        Assert.True(JsonNode.DeepEquals(await Push(a, invalid), await Push(a, invalid)));
        Assert.Equal("APPLIED", (await Push(a, Update(id, 3, "0", 3)))[0]!["status"]!.GetValue<string>());
    }

    [Fact]
    public async Task Deleted_entries_cannot_be_resurrected_by_an_old_device()
    {
        var (a, b) = await TwoDevices();
        var id = Guid.NewGuid();
        await Push(a, Create(id));
        var delete = Update(id, 2, "0", 20) with { Action = "DELETE_ENTRY", Payload = new JsonObject() };
        var result = await Push(a, delete);
        var revision = result[0]!["entity_revision"]!.GetValue<string>();
        var stale = await Push(b, Update(id, 1, "100", 30));
        Assert.Equal("ENTRY_DELETED", stale[0]!["code"]!.GetValue<string>());
        var restore = delete with { OperationId = Guid.NewGuid(), DeviceSeq = "3", Action = "RESTORE_ENTRY", BaseRevision = revision, ClientModifiedAt = Epoch.AddSeconds(40) };
        result = await Push(a, restore);
        Assert.Null(result[0]!["projection"]!["deleted_at"]);
        Assert.Equal("80", result[0]!["projection"]!["progress"]!.GetValue<string>());
    }

    [Fact]
    public async Task Identical_timestamps_converge_independently_of_arrival_order()
    {
        var (a, b) = await TwoDevices();
        var low = Guid.Parse("00000000-0000-4000-8000-000000000001");
        var high = Guid.Parse("ffffffff-ffff-4fff-8fff-ffffffffffff");
        var id = Guid.NewGuid();
        await Push(a, Create(id));
        await Push(b, Update(id, 1, "50", 20, high));
        var result = await Push(a, Update(id, 2, "10", 20, low));
        Assert.Equal("50", result[0]!["projection"]!["progress"]!.GetValue<string>());
    }

    [Fact]
    public async Task Snapshot_is_stable_then_feed_returns_later_changes_without_owner_leaks()
    {
        var a = await Login();
        var b = await Login();
        var id = Guid.NewGuid();
        await Push(a, Create(id));
        var response = await Request(a, HttpMethod.Post, "sync/snapshots");
        response.EnsureSuccessStatusCode();
        var snapshot = JsonNode.Parse(await response.Content.ReadAsStringAsync())!;
        await Push(a, Update(id, 2, "20", 20));
        var page = await Get(a, $"sync/snapshots/{snapshot["snapshot_id"]!.GetValue<string>()}/pages");
        Assert.Equal("80", page["items"]![0]!["progress"]!.GetValue<string>());
        var cursor = snapshot["cursor"]!.GetValue<string>();
        var feed = await Get(a, "sync/pull?cursor=" + Uri.EscapeDataString(cursor));
        Assert.Single(feed["events"]!.AsArray());
        Assert.Equal("20", feed["events"]![0]!["projection"]!["progress"]!.GetValue<string>());
        Assert.Empty((await Get(b, "sync/pull"))["events"]!.AsArray());
        Assert.Equal(HttpStatusCode.BadRequest, (await Request(b, HttpMethod.Get, "sync/pull?cursor=" + Uri.EscapeDataString(cursor))).StatusCode);
        Assert.Equal(HttpStatusCode.Gone, (await Request(b, HttpMethod.Get, $"sync/snapshots/{snapshot["snapshot_id"]!.GetValue<string>()}/pages")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await Request(b, HttpMethod.Get, $"library/entries/{id}/history")).StatusCode);
    }

    [Fact]
    public async Task Concurrent_commits_and_paged_feed_have_no_missing_revisions()
    {
        var (a, b) = await TwoDevices();
        var results = await Task.WhenAll(Push(a, Create(Guid.NewGuid())), Push(b, Create(Guid.NewGuid())));
        Assert.All(results, r => Assert.Equal("APPLIED", r[0]!["status"]!.GetValue<string>()));
        var page = await Get(a, "sync/pull?limit=1");
        Assert.True(page["has_more"]!.GetValue<bool>());
        Assert.Equal("1", page["events"]![0]!["revision"]!.GetValue<string>());
        page = await Get(a, "sync/pull?limit=1&cursor=" + Uri.EscapeDataString(page["next_cursor"]!.GetValue<string>()));
        Assert.False(page["has_more"]!.GetValue<bool>());
        Assert.Equal("2", page["events"]![0]!["revision"]!.GetValue<string>());
    }

    [Fact]
    public async Task Future_dates_are_not_replaced_with_receipt_time()
    {
        var a = await Login();
        var operation = Create(Guid.NewGuid()) with { ClientModifiedAt = DateTimeOffset.UtcNow.AddDays(1) };
        var result = await Push(a, operation);
        Assert.Equal("INVALID_MODIFICATION_TIME", result[0]!["code"]!.GetValue<string>());
        Assert.Empty((await Get(a, "sync/pull"))["events"]!.AsArray());
    }

    [Fact]
    public async Task History_is_bounded_but_deduplication_and_feed_survive_pruning()
    {
        var a = await Login();
        var id = Guid.NewGuid();
        var first = Create(id);
        await Push(a, first);
        var watch = Stopwatch.StartNew();
        for (var start = 2; start <= 1005; start += 100)
        {
            var commands = Enumerable.Range(start, Math.Min(100, 1006 - start)).Select(i => Update(id, i, i.ToString(), i)).ToArray();
            Assert.All((await Push(a, commands)).AsArray(), row => Assert.Equal("APPLIED", row!["status"]!.GetValue<string>()));
        }
        await using var connection = await factory.Services.GetRequiredService<Database>().Open();
        await using var count = Database.Command(connection, "SELECT count(*) FROM library_history WHERE user_id=@user", ("user", a.UserId));
        Assert.Equal(1000L, await count.ExecuteScalarAsync());
        Assert.Equal("APPLIED", (await Push(a, first))[0]!["status"]!.GetValue<string>());
        await using var receipts = Database.Command(connection, "SELECT count(*) FROM sync_receipt WHERE user_id=@user", ("user", a.UserId));
        Assert.Equal(1005L, await receipts.ExecuteScalarAsync());
        Console.WriteLine($"Synthetic 1004 updates with history pruning: {watch.ElapsedMilliseconds} ms (single run, not p95).");
    }
}
