part of 'library_repository.dart';

extension LibrarySynchronization on LibraryRepository {
  Future<String> installationId() => _run(
    (db) =>
        db.select('SELECT device_id FROM local_profile').single['device_id']
            as String,
  );

  Future<void> bindAccount(String userId, String baseUrl) => _run((db) {
    final binding = db.select('SELECT * FROM account_binding');
    if (binding.isNotEmpty &&
        (binding.single['user_id'] != userId ||
            binding.single['base_url'] != baseUrl)) {
      throw StateError('Compte ou serveur différent de cet espace local.');
    }
    db.execute('INSERT OR IGNORE INTO account_binding VALUES(1,?,?)', [
      userId,
      baseUrl,
    ]);
  });

  Future<String?> syncCursor() => _run(
    (db) =>
        db.select('SELECT cursor FROM sync_state').single['cursor'] as String?,
  );

  Future<({int pending, int rejected})> syncCounts() => _run((db) {
    final pending =
        db
                .select(
                  'SELECT count(*) n FROM outbox_operation WHERE acknowledged=0',
                )
                .single['n']
            as int;
    final rejected =
        db
                .select(
                  'SELECT count(*) n FROM outbox_operation WHERE sync_error IS NOT NULL AND error_resolved=0',
                )
                .single['n']
            as int;
    return (pending: pending, rejected: rejected);
  });

  Future<List<Map<String, Object?>>> pendingOperations() => _run((db) {
    db.execute('BEGIN IMMEDIATE');
    try {
      final rows = db.select(
        'SELECT * FROM outbox_operation WHERE acknowledged=0 ORDER BY device_seq LIMIT 50',
      );
      final operations = <Map<String, Object?>>[];
      for (final row in rows) {
        if (row['wire_json'] != null) {
          operations.add(
            Map<String, Object?>.from(
              jsonDecode(row['wire_json'] as String) as Map,
            ),
          );
          continue;
        }
        final payload = Map<String, Object?>.from(
          jsonDecode(row['payload_json'] as String) as Map,
        );
        Map<String, Object?> patch;
        if (row['changed_json'] != null) {
          patch = Map<String, Object?>.from(
            jsonDecode(row['changed_json'] as String) as Map,
          );
        } else {
          // Version-1 snapshots: derive the fields actually changed from the
          // previous durable local result, without replacing their original date.
          final previous = db.select(
            'SELECT result_json FROM outbox_operation WHERE entity_id=? AND device_seq<? ORDER BY device_seq DESC LIMIT 1',
            [row['entity_id'], row['device_seq']],
          );
          final before = previous.isEmpty
              ? null
              : Map<String, Object?>.from(
                  jsonDecode(previous.single['result_json'] as String) as Map,
                );
          patch = {
            for (final field in ['title', 'type', 'status'])
              if (before == null || before[field] != payload[field])
                field: payload[field],
            if (before == null ||
                (before['progress_milli'] == null
                        ? null
                        : Chapter.fromMilli(before['progress_milli'] as int)
                              .toString()) !=
                    payload['progress'])
              'progress': payload['progress'],
          };
        }
        final baseRows = db.select(
          'SELECT projection_json FROM sync_base WHERE entity_id=?',
          [row['entity_id']],
        );
        final base = baseRows.isEmpty
            ? null
            : Map<String, Object?>.from(
                jsonDecode(baseRows.single['projection_json'] as String) as Map,
              );
        var action = payload['action'];
        if (action == 'UPDATE_ENTRY' && base == null) {
          final earlierCreate = db.select(
            "SELECT 1 FROM outbox_operation WHERE entity_id=? AND device_seq<? AND (acknowledged=0 OR sync_error IS NULL) LIMIT 1",
            [row['entity_id'], row['device_seq']],
          );
          // Allows an explicit new edit to repair a rejected initial creation.
          if (earlierCreate.isEmpty) {
            action = 'CREATE_ENTRY';
            patch = {
              for (final field in ['title', 'type', 'status', 'progress'])
                field: payload[field],
            };
          }
        }
        final wire = <String, Object?>{
          'operation_id': row['operation_id'],
          'device_seq': '${row['device_seq']}',
          'entity_type': 'LIBRARY_ENTRY',
          'entity_id': row['entity_id'],
          'action': action,
          'base_revision': base?['revision'],
          'client_modified_at': row['created_at'],
          'payload': patch,
        };
        db.execute(
          'UPDATE outbox_operation SET wire_json=? WHERE operation_id=?',
          [jsonEncode(wire), row['operation_id']],
        );
        operations.add(wire);
      }
      db.execute('COMMIT');
      return operations;
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  });

  Future<void> acknowledge(List<Object?> results) => _run((db) {
    db.execute('BEGIN IMMEDIATE');
    try {
      for (final raw in results) {
        final result = Map<String, Object?>.from(raw as Map);
        final status = result['status'];
        if (status != 'APPLIED' &&
            status != 'IGNORED_OLDER' &&
            status != 'REJECTED') {
          continue;
        }
        final rows = db.select(
          'SELECT * FROM outbox_operation WHERE operation_id=?',
          [result['operation_id']],
        );
        if (rows.isEmpty) throw StateError('Accusé sans opération locale.');
        db.execute(
          'UPDATE outbox_operation SET acknowledged=1,sync_error=? WHERE operation_id=?',
          [
            status == 'REJECTED' ? result['code'] : null,
            result['operation_id'],
          ],
        );
        if (status != 'REJECTED') {
          db.execute(
            'UPDATE outbox_operation SET error_resolved=1 WHERE entity_id=? AND device_seq<? AND sync_error IS NOT NULL',
            [rows.single['entity_id'], rows.single['device_seq']],
          );
        }
        if (result['projection'] != null) {
          _applyProjection(
            db,
            Map<String, Object?>.from(result['projection'] as Map),
          );
        } else if (status == 'REJECTED') {
          final base = db.select(
            'SELECT projection_json FROM sync_base WHERE entity_id=?',
            [rows.single['entity_id']],
          );
          if (base.isNotEmpty) {
            _applyProjection(
              db,
              Map<String, Object?>.from(
                jsonDecode(base.single['projection_json'] as String) as Map,
              ),
            );
          }
        }
      }
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  });

  Future<void> applyFeed(List<Object?> events, String cursor) => _run((db) {
    db.execute('BEGIN IMMEDIATE');
    try {
      for (final event in events) {
        _applyProjection(
          db,
          Map<String, Object?>.from((event as Map)['projection'] as Map),
        );
      }
      db.execute('UPDATE sync_state SET cursor=? WHERE singleton=1', [cursor]);
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  });

  Future<void> applySnapshot(
    List<Object?> projections, {
    String? nextAfter,
    bool complete = false,
  }) => _run((db) {
    db.execute('BEGIN IMMEDIATE');
    try {
      for (final projection in projections) {
        final value = Map<String, Object?>.from(projection as Map);
        _applyProjection(db, value);
        db.execute('INSERT OR IGNORE INTO snapshot_seen VALUES(?)', [
          value['id'],
        ]);
      }
      if (complete) {
        db.execute(
          '''UPDATE local_library_entry SET deleted=1 WHERE id IN(SELECT entity_id FROM sync_base)
AND id NOT IN(SELECT entity_id FROM snapshot_seen) AND id NOT IN(SELECT entity_id FROM outbox_operation WHERE acknowledged=0)''',
        );
        db.execute(
          'UPDATE sync_state SET cursor=snapshot_cursor,snapshot_id=NULL,snapshot_cursor=NULL,next_after=NULL WHERE singleton=1',
        );
        db.execute('DELETE FROM snapshot_seen');
      } else {
        db.execute('UPDATE sync_state SET next_after=? WHERE singleton=1', [
          nextAfter,
        ]);
      }
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  });

  Future<void> completeSnapshot(String cursor) => _run(
    (db) => db.execute('UPDATE sync_state SET cursor=? WHERE singleton=1', [
      cursor,
    ]),
  );
}

void _applyProjection(Database db, Map<String, Object?> projection) {
  final id = projection['id'] as String;
  final previous = db.select(
    'SELECT projection_json FROM sync_base WHERE entity_id=?',
    [id],
  );
  if (previous.isNotEmpty) {
    final old = jsonDecode(previous.single['projection_json'] as String) as Map;
    if (BigInt.parse(old['revision'] as String) >
        BigInt.parse(projection['revision'] as String)) {
      projection = Map<String, Object?>.from(old);
    }
  }
  db.execute(
    'INSERT INTO sync_base VALUES(?,?) ON CONFLICT(entity_id) DO UPDATE SET projection_json=excluded.projection_json',
    [id, jsonEncode(projection)],
  );
  final display = Map<String, Object?>.from(projection);
  final pending = db.select(
    'SELECT payload_json,changed_json,wire_json FROM outbox_operation WHERE entity_id=? AND acknowledged=0 ORDER BY device_seq',
    [id],
  );
  for (final op in pending) {
    final wire = op['wire_json'] == null
        ? null
        : jsonDecode(op['wire_json'] as String) as Map;
    final payload = jsonDecode(op['payload_json'] as String) as Map;
    final patch =
        wire?['payload'] as Map? ??
        (op['changed_json'] == null
            ? {
                for (final f in ['title', 'type', 'status', 'progress'])
                  f: payload[f],
              }
            : jsonDecode(op['changed_json'] as String) as Map);
    display.addAll(Map<String, Object?>.from(patch));
    if ((wire?['action'] ?? payload['action']) == 'DELETE_ENTRY') {
      display['deleted_at'] = 'pending';
    }
    if ((wire?['action'] ?? payload['action']) == 'RESTORE_ENTRY') {
      display['deleted_at'] = null;
    }
  }
  final draft = EntryDraft(
    title: display['title'] as String,
    type: WorkType.values.firstWhere((v) => v.code == display['type']),
    status: ReadingStatus.values.firstWhere((v) => v.code == display['status']),
    progress: Chapter.parse(display['progress'] as String? ?? ''),
  );
  final owner = db
      .select('SELECT profile_id FROM local_profile')
      .single['profile_id'];
  db.execute(
    '''INSERT INTO local_library_entry(id,profile_id,title,type,status,progress_milli,local_revision,server_revision,updated_at,deleted)
VALUES(?,?,?,?,?,?,1,?,?,?) ON CONFLICT(id) DO UPDATE SET title=excluded.title,type=excluded.type,status=excluded.status,progress_milli=excluded.progress_milli,
local_revision=local_revision+1,server_revision=excluded.server_revision,updated_at=excluded.updated_at,deleted=excluded.deleted''',
    [
      id,
      owner,
      draft.title,
      draft.type.code,
      draft.status.code,
      draft.progress?.milli,
      projection['revision'],
      projection['updated_at'],
      display['deleted_at'] == null ? 0 : 1,
    ],
  );
}

extension GuestCopy on LibraryRepository {
  Future<void> copyGuest(String guestPath) => _run((db) {
    if (guestPath == path) {
      throw StateError('Source et destination identiques.');
    }
    db.execute('ATTACH DATABASE ? AS guest_source', [guestPath]);
    try {
      db.execute('BEGIN IMMEDIATE');
      try {
        if (db
                    .select('SELECT count(*) n FROM local_library_entry')
                    .single['n'] !=
                0 ||
            db.select('SELECT count(*) n FROM outbox_operation').single['n'] !=
                0) {
          throw StateError('La copie initiale exige un espace de compte vide.');
        }
        final owner = db
            .select('SELECT profile_id FROM local_profile')
            .single['profile_id'];
        final localDevice = db
            .select('SELECT device_id FROM local_profile')
            .single['device_id'];
        final sourceDevice = db
            .select('SELECT device_id FROM guest_source.local_profile')
            .single['device_id'];
        if (localDevice != sourceDevice) {
          throw StateError('Installation différente.');
        }
        db.execute(
          '''INSERT INTO local_library_entry(id,profile_id,title,type,status,progress_milli,local_revision,updated_at,deleted)
SELECT id,?,title,type,status,progress_milli,local_revision,updated_at,deleted FROM guest_source.local_library_entry''',
          [owner],
        );
        db.execute(
          '''INSERT INTO outbox_operation(operation_id,profile_id,device_id,device_seq,entity_id,schema_version,payload_json,payload_hash,result_json,created_at,changed_json)
SELECT operation_id,?,device_id,device_seq,entity_id,schema_version,payload_json,payload_hash,result_json,created_at,changed_json FROM guest_source.outbox_operation''',
          [owner],
        );
        db.execute(
          'UPDATE local_profile SET next_seq=(SELECT next_seq FROM guest_source.local_profile)',
        );
        db.execute('COMMIT');
      } catch (_) {
        db.execute('ROLLBACK');
        rethrow;
      }
    } finally {
      db.execute('DETACH DATABASE guest_source');
    }
  });
}

extension SyncRecovery on LibraryRepository {
  Future<void> resetSyncCursor() => _run(
    (db) => db.execute(
      'UPDATE sync_state SET cursor=NULL,snapshot_id=NULL,snapshot_cursor=NULL,next_after=NULL WHERE singleton=1',
    ),
  );
  Future<Map<String, Object?>> snapshotProgress() => _run(
    (db) =>
        Map<String, Object?>.from(db.select('SELECT * FROM sync_state').single),
  );
  Future<void> startSnapshot(String id, String cursor) => _run((db) {
    db.execute('BEGIN IMMEDIATE');
    try {
      db.execute('DELETE FROM snapshot_seen');
      db.execute(
        'UPDATE sync_state SET snapshot_id=?,snapshot_cursor=?,next_after=NULL WHERE singleton=1',
        [id, cursor],
      );
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  });
}

extension EntryDeletion on LibraryRepository {
  Future<void> delete(LibraryEntry entry) => _run((db) {
    db.execute('BEGIN IMMEDIATE');
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      final profile = db.select('SELECT * FROM local_profile').single;
      final op = const Uuid().v4();
      final payload = jsonEncode({
        'schema_version': 1,
        'entity_id': entry.id,
        'action': 'DELETE_ENTRY',
        'expected_local_revision': entry.localRevision,
      });
      db.execute(
        'UPDATE local_library_entry SET deleted=1,local_revision=local_revision+1,updated_at=? WHERE id=? AND local_revision=?',
        [now, entry.id, entry.localRevision],
      );
      if (db.updatedRows != 1) {
        throw StateError('La fiche a changé : rouvrez-la.');
      }
      final result = Map<String, Object?>.from(
        db.select('SELECT * FROM local_library_entry WHERE id=?', [
          entry.id,
        ]).single,
      );
      db.execute(
        '''INSERT INTO outbox_operation(operation_id,profile_id,device_id,device_seq,entity_id,schema_version,payload_json,payload_hash,result_json,created_at,changed_json)
VALUES(?,?,?,?,?,1,?,?,?,?,?)''',
        [
          op,
          profile['profile_id'],
          profile['device_id'],
          profile['next_seq'],
          entry.id,
          payload,
          sha256.convert(utf8.encode(payload)).toString(),
          jsonEncode(result),
          now,
          '{}',
        ],
      );
      db.execute('UPDATE local_profile SET next_seq=next_seq+1');
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  });
}
