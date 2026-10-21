using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using MangaManagement.Contracts;
using MangaManagement.Persistence;
using Microsoft.AspNetCore.WebUtilities;
using Npgsql;

namespace MangaManagement.Synchronization;

public sealed class SyncService(Database database)
{
    public const int MaxOperations = 100;
    public const int HistoryLimit = 1000;
    private static readonly JsonSerializerOptions Json = new() { PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower };
    private static ApiFailure Invalid(string message) => new(400, "INVALID_REQUEST", message);
    private static string Number(long value) => value.ToString(CultureInfo.InvariantCulture);
    private static long ParseNumber(string? text)
    {
        if (text is null || !long.TryParse(text, NumberStyles.None, CultureInfo.InvariantCulture, out var value) || value < 0 || Number(value) != text)
            throw Invalid("Séquence ou révision invalide.");
        return value;
    }
    private static string EncodeCursor(Guid owner, long revision) => WebEncoders.Base64UrlEncode(Encoding.UTF8.GetBytes($"1:{owner:D}:{revision}"));
    private static long DecodeCursor(Guid owner, string? cursor)
    {
        if (cursor is null) return 0;
        try
        {
            if (cursor.Length > 200) throw Invalid("Curseur invalide.");
            var parts = Encoding.UTF8.GetString(WebEncoders.Base64UrlDecode(cursor)).Split(':');
            if (parts.Length != 3 || parts[0] != "1" || !Guid.TryParse(parts[1], out var user) || user != owner)
                throw Invalid("Curseur invalide pour ce compte.");
            return ParseNumber(parts[2]);
        }
        catch (FormatException) { throw Invalid("Curseur invalide."); }
    }
    private static JsonNode? Canonical(JsonNode? node) => node switch
    {
        JsonObject obj => new JsonObject(obj.OrderBy(kv => kv.Key, StringComparer.Ordinal)
            .Select(kv => new KeyValuePair<string, JsonNode?>(kv.Key, Canonical(kv.Value)))),
        JsonArray array => new JsonArray(array.Select(Canonical).ToArray()),
        _ => node?.DeepClone()
    };

    public async Task<object> Push(SessionIdentity session, PushInput input, CancellationToken ct)
    {
        if (input.SchemaVersion != 1 || input.DeviceId != session.DeviceId || input.Operations is null || input.Operations.Length is < 1 or > MaxOperations)
            throw Invalid("Appareil, version ou taille du lot invalide.");
        var results = new List<JsonObject>();
        foreach (var operation in input.Operations)
        {
            try { results.Add(await Apply(session, operation, ct)); }
            catch (ApiFailure error)
            {
                results.Add(new JsonObject { ["operation_id"] = operation.OperationId.ToString(), ["status"] = "RETRY_LATER", ["code"] = error.Code, ["message"] = error.Message });
                break; // Do not let following commands jump a missing device sequence.
            }
        }
        return new { Results = results };
    }

    private static JsonObject Patch(SyncOperation operation)
    {
        if (operation.Payload is null || operation.EntityType != "LIBRARY_ENTRY") throw Invalid("Opération sans contenu valide.");
        JsonObject patch;
        if (operation.Action == "SET_PROGRESS")
        {
            if (operation.Payload.Any(kv => kv.Key is not ("value" or "label" or "numbering_scope")) ||
                !operation.Payload.ContainsKey("value") || operation.Payload["label"] is not null ||
                operation.Payload["numbering_scope"]?.GetValue<string>() != "default")
                throw Invalid("Numérotation non prise en charge.");
            patch = new JsonObject { ["progress"] = operation.Payload["value"]?.DeepClone() };
        }
        else patch = (JsonObject)operation.Payload.DeepClone();
        if (operation.Action is not ("CREATE_ENTRY" or "UPDATE_ENTRY" or "SET_PROGRESS" or "DELETE_ENTRY" or "RESTORE_ENTRY"))
            throw Invalid("Action inconnue.");
        if (patch.Any(kv => kv.Key is not ("title" or "type" or "status" or "progress"))) throw Invalid("Champ inconnu.");
        if (operation.Action == "CREATE_ENTRY" && new[] { "title", "type", "status", "progress" }.Any(k => !patch.ContainsKey(k)))
            throw Invalid("Création incomplète.");
        if (operation.Action is "DELETE_ENTRY" or "RESTORE_ENTRY" && patch.Count != 0) throw Invalid("Contenu inattendu.");
        foreach (var (key, value) in patch)
        {
            if (key == "progress" && value is null) continue;
            if (value is not JsonValue json || !json.TryGetValue<string>(out var text)) throw Invalid("Valeur de champ invalide.");
            if (key == "title" && (string.IsNullOrWhiteSpace(text) || text.Length > 300)) throw Invalid("Titre invalide.");
            if (key == "type" && text is not ("MANGA" or "MANHWA" or "MANHUA" or "OTHER")) throw Invalid("Type invalide.");
            if (key == "status" && text is not ("PLANNED" or "READING" or "PAUSED" or "COMPLETED" or "DROPPED")) throw Invalid("Statut invalide.");
            if (key == "progress" && (!System.Text.RegularExpressions.Regex.IsMatch(text, @"^(0|[1-9][0-9]{0,8})(\.[0-9]{1,3})?$", System.Text.RegularExpressions.RegexOptions.CultureInvariant, TimeSpan.FromMilliseconds(50))))
                throw Invalid("Progression décimale invalide.");
        }
        return patch;
    }

    private static bool Newer(JsonObject candidate, JsonNode? previous)
    {
        if (previous is null) return true;
        var comparison = DateTimeOffset.Parse(candidate["at"]!.GetValue<string>(), CultureInfo.InvariantCulture)
            .CompareTo(DateTimeOffset.Parse(previous["at"]!.GetValue<string>(), CultureInfo.InvariantCulture));
        if (comparison != 0) return comparison > 0;
        if (candidate["device"]!.GetValue<string>() == previous["device"]!.GetValue<string>())
            return ParseNumber(candidate["seq"]!.GetValue<string>()) > ParseNumber(previous["seq"]!.GetValue<string>());
        // Deterministic tie only for strictly identical timestamps. Never receipt time.
        return string.CompareOrdinal(candidate["op"]!.GetValue<string>(), previous["op"]!.GetValue<string>()) > 0;
    }

    private async Task<JsonObject> Apply(SessionIdentity session, SyncOperation operation, CancellationToken ct)
    {
        var seq = ParseNumber(operation.DeviceSeq);
        if (seq == 0 || operation.OperationId == Guid.Empty || operation.EntityId == Guid.Empty)
            throw Invalid("Identité d’opération invalide.");
        var hash = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(Canonical(JsonSerializer.SerializeToNode(operation, Json))!.ToJsonString())));
        await using var connection = await database.Open(ct);
        await using var transaction = await connection.BeginTransactionAsync(ct);
        long revision;
        await using (var guard = Database.Command(connection, "SELECT next_revision FROM user_sync_state WHERE user_id=@user FOR UPDATE", ("user", session.UserId)))
            revision = (long)(await guard.ExecuteScalarAsync(ct) ?? throw Invalid("Compte non initialisé."));
        await using (var receipt = Database.Command(connection, "SELECT payload_hash,result::text,device_id FROM sync_receipt WHERE user_id=@user AND operation_id=@id", ("user", session.UserId), ("id", operation.OperationId)))
        await using (var reader = await receipt.ExecuteReaderAsync(ct))
        {
            if (await reader.ReadAsync(ct))
            {
                if (reader.GetString(0) != hash || reader.GetGuid(2) != session.DeviceId)
                    throw new ApiFailure(409, "IDEMPOTENCY_MISMATCH", "Identifiant réutilisé avec un contenu différent.");
                return JsonNode.Parse(reader.GetString(1))!.AsObject();
            }
        }
        await using (var create = Database.Command(connection, "INSERT INTO sync_device_state(user_id,device_id) VALUES(@user,@device) ON CONFLICT DO NOTHING", ("user", session.UserId), ("device", session.DeviceId)))
            await create.ExecuteNonQueryAsync(ct);
        await using (var sequence = Database.Command(connection, "SELECT last_seq FROM sync_device_state WHERE user_id=@user AND device_id=@device", ("user", session.UserId), ("device", session.DeviceId)))
        {
            if ((long)(await sequence.ExecuteScalarAsync(ct))! + 1 != seq)
                throw new ApiFailure(409, "SEQUENCE_GAP", "Une opération précédente doit être retransmise.");
        }
        JsonObject result;
        try
        {
            if (operation.ClientModifiedAt is null || operation.ClientModifiedAt < DateTimeOffset.UnixEpoch || operation.ClientModifiedAt > DateTimeOffset.UtcNow.AddMinutes(10))
                throw new ApiFailure(422, "INVALID_MODIFICATION_TIME", "Date de modification absente ou incohérente ; corriger la saisie explicitement.");
            _ = operation.BaseRevision is null ? 0 : ParseNumber(operation.BaseRevision);
            var patch = Patch(operation);
            JsonObject? projection = null;
            var clocks = new JsonObject();
            await using (var read = Database.Command(connection, "SELECT projection::text,clocks::text FROM library_entry WHERE user_id=@user AND id=@id", ("user", session.UserId), ("id", operation.EntityId)))
            await using (var reader = await read.ExecuteReaderAsync(ct))
            {
                if (await reader.ReadAsync(ct))
                {
                    projection = JsonNode.Parse(reader.GetString(0))!.AsObject();
                    clocks = JsonNode.Parse(reader.GetString(1))!.AsObject();
                }
            }
            var before = projection?.DeepClone();
            if (operation.Action == "CREATE_ENTRY" && projection is not null) throw new ApiFailure(409, "ENTRY_EXISTS", "Cette entrée existe déjà.");
            if (projection is null && operation.Action != "CREATE_ENTRY") throw new ApiFailure(404, "NOT_FOUND", "Entrée introuvable.");
            if (projection?["deleted_at"] is not null && operation.Action is not ("RESTORE_ENTRY" or "DELETE_ENTRY"))
                throw new ApiFailure(409, "ENTRY_DELETED", "L’entrée supprimée doit être restaurée explicitement.");
            projection ??= new JsonObject { ["id"] = operation.EntityId.ToString(), ["deleted_at"] = null };
            var at = operation.ClientModifiedAt.Value.ToUniversalTime().ToString("O", CultureInfo.InvariantCulture);
            var clock = new JsonObject { ["at"] = at, ["device"] = session.DeviceId.ToString(), ["seq"] = Number(seq), ["op"] = operation.OperationId.ToString() };
            var applied = false;
            if (operation.Action is "DELETE_ENTRY" or "RESTORE_ENTRY")
            {
                if (operation.Action == "RESTORE_ENTRY" && (operation.BaseRevision != projection["revision"]?.GetValue<string>() || projection["deleted_at"] is null))
                    throw new ApiFailure(409, "REVISION_CONFLICT", "Restaurer nécessite la révision courante supprimée.");
                if (clocks.All(kv => Newer(clock, kv.Value)))
                {
                    projection["deleted_at"] = operation.Action == "DELETE_ENTRY" ? at : null;
                    clocks["lifecycle"] = clock.DeepClone();
                    applied = true;
                }
            }
            else foreach (var (field, value) in patch)
                {
                    if (Newer(clock, clocks[field]) && Newer(clock, clocks["lifecycle"]))
                    {
                        projection[field] = value?.DeepClone();
                        clocks[field] = clock.DeepClone();
                        applied = true;
                    }
                }
            projection["revision"] = Number(revision);
            if (applied)
            {
                var dates = clocks.Select(kv => kv.Value!["at"]!.GetValue<string>());
                projection["updated_at"] = dates.MaxBy(x => DateTimeOffset.Parse(x, CultureInfo.InvariantCulture));
            }
            result = new JsonObject { ["operation_id"] = operation.OperationId.ToString(), ["status"] = applied ? "APPLIED" : "IGNORED_OLDER", ["projection"] = projection.DeepClone(), ["entity_revision"] = Number(revision) };
            await using (var save = Database.Command(connection, """
                INSERT INTO library_entry(user_id,id,projection,clocks,revision) VALUES(@user,@id,@projection::jsonb,@clocks::jsonb,@revision)
                ON CONFLICT(user_id,id) DO UPDATE SET projection=EXCLUDED.projection,clocks=EXCLUDED.clocks,revision=EXCLUDED.revision
                """, ("user", session.UserId), ("id", operation.EntityId), ("projection", projection.ToJsonString()), ("clocks", clocks.ToJsonString()), ("revision", revision)))
                await save.ExecuteNonQueryAsync(ct);
            await using (var history = Database.Command(connection, """
                INSERT INTO library_history(user_id,revision,entity_id,operation_id,device_id,modified_at,status,candidate,before_projection,after_projection)
                VALUES(@user,@revision,@id,@op,@device,@at,@status,@candidate::jsonb,@before::jsonb,@after::jsonb);
                INSERT INTO user_change(user_id,revision,entity_id,projection) VALUES(@user,@revision,@id,@after::jsonb);
                UPDATE user_sync_state SET next_revision=next_revision+1 WHERE user_id=@user;
                DELETE FROM library_history WHERE user_id=@user AND revision <
                  (SELECT revision FROM library_history WHERE user_id=@user ORDER BY revision DESC OFFSET 999 LIMIT 1);
                """, ("user", session.UserId), ("revision", revision), ("id", operation.EntityId), ("op", operation.OperationId), ("device", session.DeviceId),
                ("at", operation.ClientModifiedAt.Value.UtcDateTime), ("status", applied ? "APPLIED" : "IGNORED_OLDER"), ("candidate", patch.ToJsonString()), ("before", before?.ToJsonString()), ("after", projection.ToJsonString())))
                await history.ExecuteNonQueryAsync(ct);
        }
        catch (ApiFailure error)
        {
            result = new JsonObject { ["operation_id"] = operation.OperationId.ToString(), ["status"] = "REJECTED", ["code"] = error.Code, ["message"] = error.Message };
        }
        catch (InvalidOperationException)
        {
            result = new JsonObject { ["operation_id"] = operation.OperationId.ToString(), ["status"] = "REJECTED", ["code"] = "INVALID_REQUEST", ["message"] = "Contenu de champ invalide." };
        }
        await using (var receipt = Database.Command(connection, """
            INSERT INTO sync_receipt(user_id,operation_id,device_id,device_seq,payload_hash,result)
            VALUES(@user,@op,@device,@seq,@hash,@result::jsonb);
            UPDATE sync_device_state SET last_seq=@seq WHERE user_id=@user AND device_id=@device
            """, ("user", session.UserId), ("op", operation.OperationId), ("device", session.DeviceId), ("seq", seq), ("hash", hash), ("result", result.ToJsonString())))
            await receipt.ExecuteNonQueryAsync(ct);
        await transaction.CommitAsync(ct);
        return result;
    }

    public async Task<object> Pull(SessionIdentity session, string? cursor, int limit, CancellationToken ct)
    {
        if (limit is < 1 or > 200) throw Invalid("Limite de page invalide.");
        var after = DecodeCursor(session.UserId, cursor);
        await using var connection = await database.Open(ct);
        long high, minimum;
        await using (var state = Database.Command(connection, "SELECT next_revision-1,minimum_available_revision FROM user_sync_state WHERE user_id=@user", ("user", session.UserId)))
        await using (var reader = await state.ExecuteReaderAsync(ct))
        {
            if (!await reader.ReadAsync(ct)) throw Invalid("Compte introuvable.");
            high = reader.GetInt64(0); minimum = reader.GetInt64(1);
        }
        if (after < minimum) throw new ApiFailure(410, "CURSOR_EXPIRED", "Un nouvel instantané est nécessaire ; conserver les opérations locales.");
        if (after > high) throw Invalid("Curseur en avance.");
        var events = new List<JsonObject>();
        await using var command = Database.Command(connection, "SELECT revision,projection::text FROM user_change WHERE user_id=@user AND revision>@after AND revision<=@high ORDER BY revision LIMIT @limit",
            ("user", session.UserId), ("after", after), ("high", high), ("limit", limit + 1));
        await using var rows = await command.ExecuteReaderAsync(ct);
        var next = after;
        var more = false;
        while (await rows.ReadAsync(ct))
        {
            if (events.Count == limit) { more = true; break; }
            next = rows.GetInt64(0);
            events.Add(new JsonObject { ["revision"] = Number(next), ["projection"] = JsonNode.Parse(rows.GetString(1)) });
        }
        return new { Events = events, NextCursor = EncodeCursor(session.UserId, more ? next : high), HasMore = more, MinimumAvailableRevision = Number(minimum) };
    }

    public async Task<object> History(SessionIdentity session, Guid entry, long? before, CancellationToken ct)
    {
        await using var connection = await database.Open(ct);
        await using (var exists = Database.Command(connection, "SELECT 1 FROM library_entry WHERE user_id=@user AND id=@id", ("user", session.UserId), ("id", entry)))
            if (await exists.ExecuteScalarAsync(ct) is null) throw new ApiFailure(404, "NOT_FOUND", "Entrée introuvable.");
        await using var command = Database.Command(connection, """
            SELECT revision,operation_id,device_id,modified_at,status,candidate::text,before_projection::text,after_projection::text
            FROM library_history WHERE user_id=@user AND entity_id=@id AND (@before::bigint IS NULL OR revision<@before)
            ORDER BY revision DESC LIMIT 51
            """, ("user", session.UserId), ("id", entry), ("before", before));
        await using var reader = await command.ExecuteReaderAsync(ct);
        var items = new List<object>();
        long? next = null;
        var more = false;
        while (await reader.ReadAsync(ct))
        {
            if (items.Count == 50) { more = true; break; }
            next = reader.GetInt64(0);
            items.Add(new { Revision = Number(next.Value), OperationId = reader.GetGuid(1), DeviceId = reader.GetGuid(2), ModifiedAt = reader.GetDateTime(3), Status = reader.GetString(4), Candidate = JsonNode.Parse(reader.GetString(5)), Before = reader.IsDBNull(6) ? null : JsonNode.Parse(reader.GetString(6)), After = JsonNode.Parse(reader.GetString(7)) });
        }
        return new { Items = items, NextBefore = more ? Number(next!.Value) : null };
    }

    public async Task<object> Snapshot(SessionIdentity session, CancellationToken ct)
    {
        await using var connection = await database.Open(ct);
        await using var transaction = await connection.BeginTransactionAsync(ct);
        long revision;
        await using (var state = Database.Command(connection, "SELECT next_revision-1 FROM user_sync_state WHERE user_id=@user FOR UPDATE", ("user", session.UserId)))
            revision = (long)(await state.ExecuteScalarAsync(ct))!;
        // Remove only expired snapshots for this owner; never private live data.
        await using (var cleanup = Database.Command(connection, "DELETE FROM sync_snapshot WHERE user_id=@user AND expires_at<=now()", ("user", session.UserId)))
            await cleanup.ExecuteNonQueryAsync(ct);
        await using (var quota = Database.Command(connection, "SELECT count(*) FROM sync_snapshot WHERE user_id=@user", ("user", session.UserId)))
            if ((long)(await quota.ExecuteScalarAsync(ct))! >= 3) throw new ApiFailure(429, "SNAPSHOT_LIMIT", "Réutilise l’instantané en cours ou attends son expiration.");
        var id = Guid.NewGuid();
        await using (var create = Database.Command(connection, """
            INSERT INTO sync_snapshot(id,user_id,revision) VALUES(@id,@user,@revision);
            INSERT INTO sync_snapshot_item(snapshot_id,entity_id,projection)
              SELECT @id,id,projection FROM library_entry WHERE user_id=@user
            """, ("id", id), ("user", session.UserId), ("revision", revision)))
            await create.ExecuteNonQueryAsync(ct);
        await transaction.CommitAsync(ct);
        return new { SnapshotId = id, Revision = Number(revision), Cursor = EncodeCursor(session.UserId, revision), ExpiresIn = 3600 };
    }

    public async Task<object> SnapshotPage(SessionIdentity session, Guid snapshot, Guid? after, int limit, CancellationToken ct)
    {
        if (limit is < 1 or > 200) throw Invalid("Limite de page invalide.");
        await using var connection = await database.Open(ct);
        await using var transaction = await connection.BeginTransactionAsync(ct);
        await using (var guard = Database.Command(connection, "SELECT revision FROM sync_snapshot WHERE id=@id AND user_id=@user AND expires_at>now() FOR SHARE", ("id", snapshot), ("user", session.UserId)))
            if (await guard.ExecuteScalarAsync(ct) is null) throw new ApiFailure(410, "SNAPSHOT_EXPIRED", "Instantané indisponible ; conserver les opérations locales.");
        await using var command = Database.Command(connection, """
            SELECT entity_id,projection::text FROM sync_snapshot_item WHERE snapshot_id=@id AND (@after::uuid IS NULL OR entity_id>@after)
            ORDER BY entity_id LIMIT @limit
            """, ("id", snapshot), ("after", after), ("limit", limit + 1));
        var items = new List<JsonNode?>();
        Guid? next = null;
        var more = false;
        await using (var reader = await command.ExecuteReaderAsync(ct))
        {
            while (await reader.ReadAsync(ct))
            {
                if (items.Count == limit) { more = true; break; }
                next = reader.GetGuid(0); items.Add(JsonNode.Parse(reader.GetString(1)));
            }
        }
        await transaction.CommitAsync(ct);
        return new { Items = items, NextAfter = more ? next : null };
    }
}
