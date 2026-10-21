using System.Text.Json.Nodes;

namespace MangaManagement.Synchronization;

public sealed record SyncOperation(Guid OperationId, string? DeviceSeq, Guid EntityId, string? Action,
    string? BaseRevision, DateTimeOffset? ClientModifiedAt, JsonObject? Payload, string? EntityType = "LIBRARY_ENTRY");
public sealed record PushInput(Guid DeviceId, int SchemaVersion, SyncOperation[]? Operations);
