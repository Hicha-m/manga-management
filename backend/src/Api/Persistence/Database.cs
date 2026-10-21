using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using Npgsql;

namespace MangaManagement.Persistence;

public sealed class Database(NpgsqlDataSource source)
{
    public Task<NpgsqlConnection> Open(CancellationToken ct = default) => source.OpenConnectionAsync(ct).AsTask();

    public static NpgsqlCommand Command(NpgsqlConnection connection, string sql, params (string Name, object? Value)[] values)
    {
        var command = new NpgsqlCommand(sql, connection);
        foreach (var (name, value) in values)
            command.Parameters.AddWithValue(name, value ?? DBNull.Value);
        return command;
    }

    public async Task Migrate(CancellationToken ct = default)
    {
        await using var connection = await Open(ct);
        await using var transaction = await connection.BeginTransactionAsync(ct);
        // Serialize concurrent migration processes, including the first table creation.
        await using (var command = Command(connection, "SELECT pg_advisory_xact_lock(738419201)"))
            await command.ExecuteNonQueryAsync(ct);
        await using (var command = Command(connection, "CREATE TABLE IF NOT EXISTS schema_migration (name text PRIMARY KEY, sha256 char(64) NOT NULL, applied_at timestamptz NOT NULL DEFAULT now())"))
            await command.ExecuteNonQueryAsync(ct);
        var assembly = Assembly.GetExecutingAssembly();
        foreach (var name in assembly.GetManifestResourceNames().Where(n => n.EndsWith(".sql", StringComparison.Ordinal)).Order())
        {
            using var reader = new StreamReader(assembly.GetManifestResourceStream(name)!);
            var sql = await reader.ReadToEndAsync(ct);
            var hash = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(sql)));
            await using var check = Command(connection, "SELECT sha256 FROM schema_migration WHERE name=@name", ("name", name));
            var existing = await check.ExecuteScalarAsync(ct) as string;
            if (existing is not null)
            {
                if (existing != hash) throw new InvalidOperationException("An applied migration has changed; create a new migration.");
                continue;
            }
            await using (var command = Command(connection, sql)) await command.ExecuteNonQueryAsync(ct);
            await using var record = Command(connection, "INSERT INTO schema_migration(name, sha256) VALUES (@name, @hash)", ("name", name), ("hash", hash));
            await record.ExecuteNonQueryAsync(ct);
        }
        await transaction.CommitAsync(ct);
    }

    public async Task<bool> Ready(CancellationToken ct)
    {
        await using var connection = await Open(ct);
        await using var command = Command(connection, "SELECT EXISTS (SELECT 1 FROM schema_migration WHERE name LIKE '%.002_synchronization.sql')");
        return await command.ExecuteScalarAsync(ct) is true;
    }
}
