import 'dart:convert';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

import 'entry_details.dart';
import 'library_entry.dart';
import 'title_search.dart';
import '../backup/backup_format.dart';
import '../trackers/anilist_client.dart';

part 'library_sync.dart';
part 'library_imports.dart';
part 'library_backup.dart';
part 'library_trackers.dart';

class LibraryRepository {
  LibraryRepository._(this.path);
  final String path;

  static Future<LibraryRepository> open(String path, {String? deviceId}) async {
    final repository = LibraryRepository._(path);
    await repository._run((db) {
      final version = db.userVersion;
      if (version > 6) {
        throw StateError('Version locale plus récente : mise à jour requise.');
      }
      if (version == 0) {
        db.execute('BEGIN IMMEDIATE');
        try {
          db.execute('''
CREATE TABLE local_profile (
 singleton INTEGER PRIMARY KEY CHECK(singleton = 1),
 profile_id TEXT NOT NULL UNIQUE, device_id TEXT NOT NULL,
 next_seq INTEGER NOT NULL CHECK(next_seq > 0)
);
CREATE TABLE local_library_entry (
 position INTEGER PRIMARY KEY AUTOINCREMENT, id TEXT NOT NULL UNIQUE,
 profile_id TEXT NOT NULL REFERENCES local_profile(profile_id),
 title TEXT NOT NULL CHECK(length(trim(title)) BETWEEN 1 AND 300),
 type TEXT NOT NULL CHECK(type IN ('MANGA','MANHWA','MANHUA','OTHER')),
 status TEXT NOT NULL CHECK(status IN ('PLANNED','READING','PAUSED','COMPLETED','DROPPED')),
 progress_milli INTEGER CHECK(progress_milli IS NULL OR
   (typeof(progress_milli) = 'integer' AND progress_milli BETWEEN 0 AND 999999999999)),
 local_revision INTEGER NOT NULL CHECK(local_revision > 0),
 server_revision TEXT, updated_at TEXT NOT NULL
);
CREATE INDEX entry_owner_position ON local_library_entry(profile_id, position DESC);
CREATE TABLE outbox_operation (
 operation_id TEXT PRIMARY KEY, profile_id TEXT NOT NULL REFERENCES local_profile(profile_id),
 device_id TEXT NOT NULL, device_seq INTEGER NOT NULL,
 entity_id TEXT NOT NULL REFERENCES local_library_entry(id),
 schema_version INTEGER NOT NULL, payload_json TEXT NOT NULL,
 payload_hash TEXT NOT NULL, result_json TEXT NOT NULL, created_at TEXT NOT NULL,
 UNIQUE(profile_id, device_id, device_seq)
);
''');
          db.execute('INSERT INTO local_profile VALUES(1, ?, ?, 1)', [
            const Uuid().v4(),
            deviceId ?? const Uuid().v4(),
          ]);
          db.userVersion = 1;
          db.execute('COMMIT');
        } catch (_) {
          db.execute('ROLLBACK');
          rethrow;
        }
      }
      if (db.userVersion < 2) {
        db.execute('BEGIN IMMEDIATE');
        try {
          db.execute('''
ALTER TABLE local_library_entry ADD COLUMN deleted INTEGER NOT NULL DEFAULT 0;
ALTER TABLE outbox_operation ADD COLUMN acknowledged INTEGER NOT NULL DEFAULT 0;
ALTER TABLE outbox_operation ADD COLUMN sync_error TEXT;
ALTER TABLE outbox_operation ADD COLUMN wire_json TEXT;
ALTER TABLE outbox_operation ADD COLUMN changed_json TEXT;
ALTER TABLE outbox_operation ADD COLUMN error_resolved INTEGER NOT NULL DEFAULT 0;
CREATE TABLE sync_base (entity_id TEXT PRIMARY KEY, projection_json TEXT NOT NULL);
CREATE TABLE sync_state (singleton INTEGER PRIMARY KEY CHECK(singleton=1), cursor TEXT, snapshot_id TEXT, snapshot_cursor TEXT, next_after TEXT);
CREATE TABLE snapshot_seen(entity_id TEXT PRIMARY KEY);
INSERT INTO sync_state(singleton) VALUES(1);
CREATE TABLE account_binding(singleton INTEGER PRIMARY KEY CHECK(singleton=1), user_id TEXT NOT NULL, base_url TEXT NOT NULL);
CREATE INDEX outbox_pending ON outbox_operation(acknowledged,device_seq);
''');
          db.userVersion = 2;
          db.execute('COMMIT');
        } catch (_) {
          db.execute('ROLLBACK');
          rethrow;
        }
      }
      if (db.userVersion < 3) {
        db.execute('BEGIN IMMEDIATE');
        try {
          db.execute('''
CREATE TABLE import_job(id TEXT PRIMARY KEY, file_hash TEXT NOT NULL, format TEXT NOT NULL, phase TEXT NOT NULL, created_at TEXT NOT NULL, confirmed_at TEXT);
CREATE TABLE import_row(job_id TEXT NOT NULL REFERENCES import_job(id), row_number INTEGER NOT NULL, raw_json TEXT NOT NULL, effective_progress TEXT, target_id TEXT, expected_revision INTEGER, state TEXT NOT NULL, message TEXT, selected INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(job_id,row_number));
CREATE INDEX import_ready ON import_row(job_id,state,row_number);
CREATE TABLE local_source_binding(namespace TEXT NOT NULL, external_id TEXT NOT NULL, entity_id TEXT NOT NULL REFERENCES local_library_entry(id), PRIMARY KEY(namespace,external_id));
''');
          db.userVersion = 3;
          db.execute('COMMIT');
        } catch (_) {
          db.execute('ROLLBACK');
          rethrow;
        }
      }
      if (db.userVersion < 4) {
        db.execute('BEGIN IMMEDIATE');
        try {
          db.execute(
            'CREATE TABLE restored_import_provenance(backup_hash TEXT PRIMARY KEY,manifest_json TEXT NOT NULL,provenance_jsonl TEXT NOT NULL)',
          );
          db.userVersion = 4;
          db.execute('COMMIT');
        } catch (_) {
          db.execute('ROLLBACK');
          rethrow;
        }
      }
      if (db.userVersion < 5) {
        db.execute('BEGIN IMMEDIATE');
        try {
          db.execute('''
CREATE TABLE tracker_account(provider TEXT PRIMARY KEY, user_name TEXT NOT NULL, enabled INTEGER NOT NULL, synced_at TEXT);
CREATE TABLE tracker_state(provider TEXT NOT NULL, external_id TEXT NOT NULL, progress INTEGER NOT NULL, status TEXT NOT NULL, PRIMARY KEY(provider,external_id));
CREATE INDEX entry_owner_recent ON local_library_entry(profile_id, updated_at DESC, position DESC);
CREATE INDEX outbox_entity ON outbox_operation(entity_id, device_seq DESC);
''');
          db.userVersion = 5;
          db.execute('COMMIT');
        } catch (_) {
          db.execute('ROLLBACK');
          rethrow;
        }
      }
      if (db.userVersion < 6) {
        db.execute('BEGIN IMMEDIATE');
        try {
          db.execute(
            'CREATE TABLE entry_details(entity_id TEXT PRIMARY KEY REFERENCES local_library_entry(id), details_json TEXT NOT NULL, other_titles TEXT NOT NULL)',
          );
          db.userVersion = 6;
          db.execute('COMMIT');
        } catch (_) {
          db.execute('ROLLBACK');
          rethrow;
        }
      }
      if (deviceId != null &&
          db
                  .select('SELECT device_id FROM local_profile')
                  .single['device_id'] !=
              deviceId) {
        throw StateError('Cet espace appartient à une autre installation.');
      }
    });
    return repository;
  }

  Future<T> _run<T>(T Function(Database) work) {
    final dbPath = path;
    return Isolate.run(() {
      final db = sqlite3.open(dbPath);
      try {
        db.createFunction(
          functionName: 'manga_search',
          argumentCount: const AllowedArgumentCount(1),
          deterministic: true,
          function: (args) => foldTitleForSearch(args[0] as String? ?? ''),
        );
        db.execute('PRAGMA foreign_keys=ON');
        db.execute('PRAGMA busy_timeout=5000');
        db.execute('PRAGMA journal_mode=WAL');
        db.execute('PRAGMA synchronous=FULL');
        return work(db);
      } finally {
        db.close();
      }
    });
  }

  Future<LibraryPageData> page({
    int? before,
    String query = '',
    int limit = 50,
    ReadingStatus? status,
    bool recentFirst = false,
  }) {
    if (limit < 1 || limit > 100) throw ArgumentError.value(limit, 'limit');
    if (query.length > 300) {
      throw const FormatException('Recherche limitée à 300 caractères.');
    }
    final escaped = foldTitleForSearch(query)
        .replaceAll('\\', '\\\\')
        .replaceAll('%', '\\%')
        .replaceAll('_', '\\_');
    return _run((db) {
      const owner = '(SELECT profile_id FROM local_profile WHERE singleton=1)';
      final predicate = escaped.isEmpty
          ? '1=1'
          : r"(manga_search(title) LIKE ? ESCAPE '\' OR id IN (SELECT entity_id FROM entry_details WHERE manga_search(other_titles) LIKE ? ESCAPE '\'))";
      final byStatus = status == null ? '1=1' : 'status=?';
      final filters = [
        ?status?.code,
        if (escaped.isNotEmpty) ...['%$escaped%', '%$escaped%'],
      ];
      final after = recentFirst
          ? '(updated_at,position) < (SELECT updated_at,position FROM local_library_entry WHERE position=?)'
          : 'position < ?';
      final order = recentFirst
          ? 'updated_at DESC, position DESC'
          : 'position DESC';
      final rows = db.select(
        '''SELECT *,(SELECT details_json FROM entry_details WHERE entity_id=id) AS details_json
FROM local_library_entry WHERE profile_id=$owner AND deleted=0 AND (? IS NULL OR $after)
 AND $byStatus AND $predicate ORDER BY $order LIMIT ?''',
        [before, before, ...filters, limit + 1],
      );
      final total =
          db.select(
                '''SELECT count(*) AS n FROM local_library_entry
WHERE profile_id=$owner AND deleted=0 AND $byStatus AND $predicate ''',
                filters,
              ).first['n']
              as int;
      return LibraryPageData(
        rows.take(limit).map(LibraryEntry.fromMap).toList(),
        rows.length > limit,
        total,
      );
    });
  }

  /// Projection and durable local command are committed together. This staging
  /// envelope is not sent to the future sync API without a versioned adapter.
  Future<LibraryEntry> save(
    EntryDraft draft, {
    LibraryEntry? original,
    String? operationId,
  }) {
    final op = operationId ?? const Uuid().v4();
    return _run((db) {
      db.execute('BEGIN IMMEDIATE');
      try {
        final result = _saveDraft(
          db,
          draft,
          original: original,
          operationId: op,
        );
        db.execute('COMMIT');
        return result;
      } catch (_) {
        db.execute('ROLLBACK');
        rethrow;
      }
    });
  }
}

LibraryEntry _saveDraft(
  Database db,
  EntryDraft draft, {
  LibraryEntry? original,
  required String operationId,
  String? entityId,
  DateTime? modifiedAt,
}) {
  final id = entityId ?? original?.id ?? operationId;
  final payload = jsonEncode({
    'schema_version': 1,
    'entity_id': id,
    'action': original == null ? 'CREATE_ENTRY' : 'UPDATE_ENTRY',
    'expected_local_revision': original?.localRevision,
    'title': draft.title,
    'type': draft.type.code,
    'status': draft.status.code,
    'progress': draft.progress?.toString(),
    'numbering_scope': 'default',
  });
  final hash = sha256.convert(utf8.encode(payload)).toString();
  final previous = db.select(
    'SELECT * FROM outbox_operation WHERE operation_id=?',
    [operationId],
  );
  if (previous.isNotEmpty) {
    if (previous.single['payload_hash'] != hash) {
      throw StateError(
        'Identifiant d’opération réutilisé avec un autre contenu.',
      );
    }
    return LibraryEntry.fromMap(
      Map<String, Object?>.from(
        jsonDecode(previous.single['result_json'] as String) as Map,
      ),
    );
  }
  final profile = db.select('SELECT * FROM local_profile').single;
  final now = (modifiedAt ?? DateTime.now()).toUtc().toIso8601String();
  if (original == null) {
    db.execute(
      '''INSERT INTO local_library_entry(id,profile_id,title,type,status,progress_milli,local_revision,updated_at)
VALUES(?,?,?,?,?,?,1,?)''',
      [
        id,
        profile['profile_id'],
        draft.title,
        draft.type.code,
        draft.status.code,
        draft.progress?.milli,
        now,
      ],
    );
  } else {
    db.execute(
      '''UPDATE local_library_entry SET title=?,type=?,status=?,progress_milli=?,local_revision=local_revision+1,updated_at=?
WHERE id=? AND profile_id=? AND local_revision=? AND deleted=0''',
      [
        draft.title,
        draft.type.code,
        draft.status.code,
        draft.progress?.milli,
        now,
        id,
        profile['profile_id'],
        original.localRevision,
      ],
    );
    if (db.updatedRows != 1) {
      throw StateError(
        'Cette entrée a changé. Rouvrez sa fiche avant de réessayer.',
      );
    }
  }
  final result = db.select(
    'SELECT * FROM local_library_entry WHERE id=? AND profile_id=?',
    [id, profile['profile_id']],
  ).single;
  final changes = <String, Object?>{
    if (original == null || original.title != draft.title) 'title': draft.title,
    if (original == null || original.type != draft.type)
      'type': draft.type.code,
    if (original == null || original.status != draft.status)
      'status': draft.status.code,
    if (original == null || original.progress?.milli != draft.progress?.milli)
      'progress': draft.progress?.toString(),
  };
  db.execute(
    '''INSERT INTO outbox_operation(operation_id,profile_id,device_id,device_seq,entity_id,schema_version,payload_json,payload_hash,result_json,created_at,changed_json)
VALUES(?,?,?,?,?,1,?,?,?,?,?)''',
    [
      operationId,
      profile['profile_id'],
      profile['device_id'],
      profile['next_seq'],
      id,
      payload,
      hash,
      jsonEncode(Map<String, Object?>.from(result)),
      now,
      jsonEncode(changes),
    ],
  );
  db.execute('UPDATE local_profile SET next_seq=next_seq+1');
  return LibraryEntry.fromMap(result);
}
