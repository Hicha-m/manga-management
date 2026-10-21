part of 'library_repository.dart';

extension LibraryBackup on LibraryRepository {
  Future<Map<String, Object?>?> importBackupManifest(String job) => _run((db) {
    final row = db.select(
      'SELECT raw_json FROM import_row WHERE job_id=? ORDER BY row_number LIMIT 1',
      [job],
    );
    if (row.isEmpty) return null;
    final raw = jsonDecode(row.single['raw_json'] as String) as Map;
    final hash = (raw['extras'] as Map?)?['backup_hash'];
    if (hash == null) return null;
    final manifests = db.select(
      'SELECT manifest_json FROM restored_import_provenance WHERE backup_hash=?',
      [hash],
    );
    return manifests.isEmpty
        ? null
        : Map<String, Object?>.from(
            jsonDecode(manifests.single['manifest_json'] as String) as Map,
          );
  });

  Future<bool> backupOriginMatches(Map<String, Object?> origin) => _run((db) {
    final bound = db.select('SELECT user_id,base_url FROM account_binding');
    return bound.isEmpty
        ? origin['kind'] == 'LOCAL'
        : origin['kind'] == 'ACCOUNT' &&
              bound.single['user_id'] == origin['account_id'] &&
              bound.single['base_url'] == origin['server'];
  });

  /// One read transaction: edits made while encoding cannot mix revisions.
  Future<String> exportPrivateBackup() => _run((db) {
    db.execute('BEGIN');
    try {
      final count =
          db
                  .select(
                    'SELECT count(*) n FROM local_library_entry WHERE deleted=0',
                  )
                  .single['n']
              as int;
      final rows = db
          .select(
            'SELECT count(*) n,coalesce(sum(length(raw_json)),0) size FROM import_row',
          )
          .single;
      final archived =
          db
                  .select(
                    'SELECT coalesce(sum(length(provenance_jsonl)),0) size FROM restored_import_provenance',
                  )
                  .single['size']
              as int;
      if (count > BackupFormat.maxEntries ||
          (rows['n'] as int) > BackupFormat.maxHistory ||
          (rows['size'] as int) + archived > BackupFormat.maxBytes) {
        throw const FormatException(
          'La bibliothèque ou son journal dépasse les limites de sauvegarde (20 Mio / 20 000 lectures / 100 000 lignes de provenance).',
        );
      }
      final entries = db
          .select(
            'SELECT id,title,type,status,progress_milli,updated_at FROM local_library_entry WHERE deleted=0 ORDER BY position',
          )
          .map(
            (r) => <String, Object?>{
              'id': r['id'],
              'title': r['title'],
              'type': r['type'],
              'status': r['status'],
              'progress': r['progress_milli'] == null
                  ? null
                  : Chapter.fromMilli(r['progress_milli'] as int).toString(),
              'modified_at': r['updated_at'],
            },
          )
          .toList();
      final sources = db
          .select(
            'SELECT namespace,external_id,entity_id FROM local_source_binding WHERE entity_id IN (SELECT id FROM local_library_entry WHERE deleted=0) ORDER BY namespace,external_id LIMIT 140001',
          )
          .map((r) => Map<String, Object?>.from(r))
          .toList();
      if (sources.length > BackupFormat.maxSources) {
        throw const FormatException('Trop d’identifiants à sauvegarder.');
      }
      final history = <Map<String, Object?>>[];
      final historyHashes = <String>{};
      void addHistory(Map<String, Object?> record) {
        if (historyHashes.add(
          sha256.convert(utf8.encode(jsonEncode(record))).toString(),
        )) {
          history.add(record);
        }
        if (history.length > BackupFormat.maxHistory) {
          throw const FormatException(
            'Journal de sauvegarde limité à 100 000 lignes.',
          );
        }
      }

      for (final row in db.select(
        'SELECT j.id,j.file_hash,j.format,j.phase,j.created_at,j.confirmed_at,r.row_number,r.raw_json,r.effective_progress,r.target_id,r.expected_revision,r.state,r.message,r.selected FROM import_job j JOIN import_row r ON r.job_id=j.id ORDER BY j.created_at,j.id,r.row_number',
      )) {
        addHistory({
          'job': {
            for (final key in [
              'id',
              'file_hash',
              'format',
              'phase',
              'created_at',
              'confirmed_at',
            ])
              key: row[key],
          },
          'row': {
            for (final key in [
              'row_number',
              'raw_json',
              'effective_progress',
              'target_id',
              'expected_revision',
              'state',
              'message',
              'selected',
            ])
              key: row[key],
          },
        });
      }
      for (final attachment in db.select(
        'SELECT provenance_jsonl FROM restored_import_provenance ORDER BY backup_hash',
      )) {
        for (final line in const LineSplitter().convert(
          attachment['provenance_jsonl'] as String,
        )) {
          addHistory(Map<String, Object?>.from(jsonDecode(line) as Map));
        }
      }
      final bound = db.select('SELECT user_id,base_url FROM account_binding');
      final output = BackupFormat.encode(
        entries: entries,
        sources: sources,
        history: history,
        origin: bound.isEmpty
            ? {'kind': 'LOCAL'}
            : {
                'kind': 'ACCOUNT',
                'account_id': bound.single['user_id'],
                'server': bound.single['base_url'],
              },
      );
      db.execute('COMMIT');
      return output;
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  });
}
