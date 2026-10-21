part of 'library_repository.dart';

String _derivedEntry(String namespace, String value) => namespace == 'entry'
    ? value.toLowerCase()
    : const Uuid().v5(
        Namespace.url.value,
        'manga-management:$namespace:$value',
      );

List<MapEntry<String, String>> _importReferences(Map<String, Object?> raw) {
  final refs = Map<String, String>.from(raw['references'] as Map).entries
      .toList();
  final extras = raw['extras'] as Map?;
  for (final source in extras?['backup_sources'] as List? ?? []) {
    refs.add(
      MapEntry(source['namespace'] as String, source['external_id'] as String),
    );
  }
  return refs;
}

extension LibraryImports on LibraryRepository {
  Future<String> stageImport(
    String hash,
    String format,
    List<Map<String, Object?>> rows, {
    List<int>? backupBytes,
  }) {
    if (rows.length > 20000) {
      throw const FormatException('Import limité à 20 000 lignes.');
    }
    final job = const Uuid().v4();
    return _run((db) {
      final backup = backupBytes == null
          ? null
          : BackupFormat.decode(backupBytes);
      db.execute('BEGIN IMMEDIATE');
      try {
        db.execute('INSERT INTO import_job VALUES(?,?,?,\'PREVIEW\',?,NULL)', [
          job,
          hash,
          format,
          DateTime.now().toUtc().toIso8601String(),
        ]);
        if (backup != null) {
          db.execute(
            'INSERT OR IGNORE INTO restored_import_provenance VALUES(?,?,?)',
            [backup.hash, jsonEncode(backup.manifest), backup.provenance],
          );
        }
        final newGroups = <String, int>{};
        for (var index = 0; index < rows.length; index++) {
          final raw = Map<String, Object?>.from(rows[index]);
          final number = index + 1;
          final refs = Map<String, String>.from(raw['references'] as Map);
          String? problem = raw['problem'] as String?;
          if (refs['entry'] != null &&
              !RegExp(
                r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
                caseSensitive: false,
              ).hasMatch(refs['entry']!)) {
            problem ??= 'Identifiant interne invalide.';
          }
          final candidates = <String>{};
          for (final ref in _importReferences(raw)) {
            final bindings = db.select(
              'SELECT entity_id FROM local_source_binding WHERE namespace=? AND external_id=?',
              [ref.key, ref.value],
            );
            candidates.addAll(bindings.map((r) => r['entity_id'] as String));
            final id = _derivedEntry(ref.key, ref.value);
            if (db.select('SELECT 1 FROM local_library_entry WHERE id=?', [
              id,
            ]).isNotEmpty) {
              candidates.add(id);
            }
          }
          if (candidates.length > 1) problem ??= 'Plusieurs entrées correspondent aux identifiants ; aucune fusion automatique.';
          String id;
          if (candidates.length == 1) {
            id = candidates.single;
          } else {
            const priority = [
              'entry',
              'mal_manga',
              'anilist_manga',
              'comick_hid',
              'comick_internal',
              'mangaupdates',
            ];
            final key = priority.where(refs.containsKey).firstOrNull;
            id = key == null
                ? const Uuid().v5(
                    Namespace.url.value,
                    'manga-management:file:$hash:${raw['number']}',
                  )
                : _derivedEntry(key, refs[key]!);
          }
          final found = db.select(
            'SELECT * FROM local_library_entry WHERE id=?',
            [id],
          );
          String state;
          int? expected;
          if (found.isNotEmpty) {
            expected = found.single['local_revision'] as int;
            if (found.single['deleted'] == 1) {
              problem ??=
                  'Entrée supprimée : restauration explicite nécessaire.';
            }
            state = problem == null ? 'EXISTING' : 'REVIEW';
          } else if (problem != null) {
            state = 'REVIEW';
          } else if (newGroups.containsKey(id)) {
            final first = db.select(
              'SELECT * FROM import_row WHERE job_id=? AND row_number=?',
              [job, newGroups[id]],
            ).single;
            final baseline = Map<String, Object?>.from(
              jsonDecode(first['raw_json'] as String) as Map,
            );
            if (baseline['type'] != raw['type'] || first['state'] == 'REVIEW') {
              state = 'REVIEW';
              problem = 'Types contradictoires pour le même identifiant.';
              db.execute(
                'UPDATE import_row SET state=\'REVIEW\',message=? WHERE job_id=? AND row_number=?',
                [problem, job, newGroups[id]],
              );
            } else {
              state = 'GROUPED';
              problem = 'Progression agrégée dans la nouvelle entrée (MAX initial uniquement).';
              final current = Chapter.parse(
                first['effective_progress'] as String? ?? '',
              );
              final candidate = Chapter.parse(raw['progress'] as String? ?? '');
              if (candidate != null &&
                  (current == null || candidate.milli > current.milli)) {
                db.execute(
                  'UPDATE import_row SET effective_progress=? WHERE job_id=? AND row_number=?',
                  [candidate.toString(), job, newGroups[id]],
                );
              }
            }
          } else {
            state = 'NEW';
            newGroups[id] = number;
          }
          db.execute(
            'INSERT INTO import_row(job_id,row_number,raw_json,effective_progress,target_id,expected_revision,state,message) VALUES(?,?,?,?,?,?,?,?)',
            [
              job,
              number,
              jsonEncode(raw),
              raw['progress'],
              id,
              expected,
              state,
              problem ??
                  (state == 'EXISTING'
                      ? 'Existant : chapitre ${found.single['progress_milli'] == null ? "inconnu" : Chapter.fromMilli(found.single['progress_milli'] as int)} ; import : ${raw['progress'] ?? "inconnu"}. ${((raw['extras'] as Map?)?['backup_hash'] != null) ? "La sélection restaure la fiche complète." : "Titre et type existants conservés."}'
                      : null),
            ],
          );
        }
        db.execute('COMMIT');
        return job;
      } catch (_) {
        db.execute('ROLLBACK');
        rethrow;
      }
    });
  }

  Future<List<Map<String, Object?>>> importJobs() => _run(
    (db) => db
        .select('SELECT * FROM import_job ORDER BY created_at DESC LIMIT 10')
        .map((r) => Map<String, Object?>.from(r))
        .toList(),
  );
  Future<Map<String, Object?>> importSummary(String job) => _run((db) {
    final row = db.select('SELECT * FROM import_job WHERE id=?', [job]);
    if (row.isEmpty) throw StateError('Import introuvable.');
    final counts = <String, int>{};
    for (final r in db.select(
      'SELECT state,count(*) n FROM import_row WHERE job_id=? GROUP BY state',
      [job],
    )) {
      counts[r['state'] as String] = r['n'] as int;
    }
    return {
      ...row.single,
      'counts': counts,
      'total': counts.values.fold<int>(0, (a, b) => a + b),
    };
  });
  Future<List<Map<String, Object?>>> importPage(String job, {int after = 0}) =>
      _run(
        (db) => db
            .select(
              'SELECT * FROM import_row WHERE job_id=? AND row_number>? ORDER BY row_number LIMIT 50',
              [job, after],
            )
            .map((r) => Map<String, Object?>.from(r))
            .toList(),
      );

  Future<void> selectImportRow(String job, int row, bool selected) =>
      _run((db) {
        db.execute('BEGIN IMMEDIATE');
        try {
          if (db.select('SELECT phase FROM import_job WHERE id=?', [
                job,
              ]).single['phase'] !=
              'PREVIEW') {
            throw StateError('Import déjà confirmé.');
          }
          final current = db.select(
            'SELECT target_id,state FROM import_row WHERE job_id=? AND row_number=?',
            [job, row],
          ).single;
          if (current['state'] != 'EXISTING') {
            throw StateError(
              'Cette ligne ne peut pas écraser une entrée existante.',
            );
          }
          if (selected) {
            db.execute(
              'UPDATE import_row SET selected=0 WHERE job_id=? AND target_id=?',
              [job, current['target_id']],
            );
          }
          db.execute(
            'UPDATE import_row SET selected=? WHERE job_id=? AND row_number=?',
            [selected ? 1 : 0, job, row],
          );
          db.execute('COMMIT');
        } catch (_) {
          db.execute('ROLLBACK');
          rethrow;
        }
      });

  Future<void> confirmImport(String job) => _run((db) {
    db.execute('BEGIN IMMEDIATE');
    try {
      db.execute(
        "UPDATE import_job SET phase='RUNNING',confirmed_at=? WHERE id=? AND phase='PREVIEW'",
        [DateTime.now().toUtc().toIso8601String(), job],
      );
      if (db.updatedRows != 1) throw StateError('Import déjà confirmé.');
      db.execute(
        "UPDATE import_row SET state=CASE WHEN state='NEW' THEN 'READY_CREATE' WHEN state='EXISTING' AND selected=1 THEN 'READY_UPDATE' WHEN state='EXISTING' THEN 'SKIPPED' ELSE state END WHERE job_id=?",
        [job],
      );
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  });
  Future<void> cancelImport(String job) => _run(
    (db) => db.execute(
      "UPDATE import_job SET phase='CANCELLED' WHERE id=? AND phase='RUNNING'",
      [job],
    ),
  );
  Future<void> resumeImport(String job) => _run(
    (db) => db.execute(
      "UPDATE import_job SET phase='RUNNING' WHERE id=? AND phase='CANCELLED'",
      [job],
    ),
  );

  Future<int> applyImportBatch(String job) => _run((db) {
    db.execute('BEGIN IMMEDIATE');
    try {
      final header = db.select('SELECT * FROM import_job WHERE id=?', [
        job,
      ]).single;
      if (header['phase'] != 'RUNNING') {
        db.execute('COMMIT');
        return 0;
      }
      final rows = db.select(
        "SELECT * FROM import_row WHERE job_id=? AND state IN ('READY_CREATE','READY_UPDATE') ORDER BY row_number LIMIT 100",
        [job],
      );
      for (final row in rows) {
        db.execute('SAVEPOINT import_line');
        try {
          final raw = Map<String, Object?>.from(
            jsonDecode(row['raw_json'] as String) as Map,
          );
          final id = row['target_id'] as String;

          for (final ref in _importReferences(raw)) {
            final binding = db.select(
              'SELECT entity_id FROM local_source_binding WHERE namespace=? AND external_id=?',
              [ref.key, ref.value],
            );
            if (binding.isNotEmpty && binding.single['entity_id'] != id) {
              throw StateError(
                'Identifiant associé ailleurs : revue nécessaire.',
              );
            }
          }
          final existing = db.select(
            'SELECT * FROM local_library_entry WHERE id=?',
            [id],
          );
          LibraryEntry? original;
          if (row['state'] == 'READY_UPDATE') {
            if (existing.isEmpty ||
                existing.single['local_revision'] != row['expected_revision'] ||
                existing.single['deleted'] == 1) {
              throw StateError(
                'La fiche a changé depuis l’aperçu ; aucun écrasement.',
              );
            }
            original = LibraryEntry.fromMap(existing.single);
          } else if (existing.isNotEmpty) {
            throw StateError(
              'Entrée apparue depuis l’aperçu ; revue nécessaire.',
            );
          }
          final restoring = (raw['extras'] as Map?)?['backup_hash'] != null;
          final draft = EntryDraft(
            title: restoring
                ? raw['title'] as String
                : original?.title ?? raw['title'] as String,
            type:
                (restoring ? null : original?.type) ??
                WorkType.values.firstWhere((v) => v.code == raw['type']),
            status: original != null && raw['source_status'] == null
                ? original.status
                : ReadingStatus.values.firstWhere(
                    (v) => v.code == raw['status'],
                  ),
            progress: original != null && raw['progress'] == null && !restoring
                ? original.progress
                : Chapter.parse(row['effective_progress'] as String? ?? ''),
          );
          final op = const Uuid().v5(
            Namespace.url.value,
            'manga-management:import:$job:${row['row_number']}',
          );
          _saveDraft(
            db,
            draft,
            original: original,
            operationId: op,
            entityId: id,
            modifiedAt: DateTime.parse(header['confirmed_at'] as String),
          );
          for (final ref in _importReferences(raw)) {
            db.execute(
              'INSERT OR IGNORE INTO local_source_binding VALUES(?,?,?)',
              [ref.key, ref.value, id],
            );
          }
          db.execute(
            "UPDATE import_row SET state='APPLIED',message=NULL WHERE job_id=? AND row_number=?",
            [job, row['row_number']],
          );
          db.execute('RELEASE import_line');
        } on StateError catch (error) {
          db.execute('ROLLBACK TO import_line');
          db.execute('RELEASE import_line');
          db.execute(
            "UPDATE import_row SET state='REVIEW',message=? WHERE job_id=? AND row_number=?",
            [error.message, job, row['row_number']],
          );
        }
      }
      if (db.select(
        "SELECT 1 FROM import_row WHERE job_id=? AND state IN ('READY_CREATE','READY_UPDATE') LIMIT 1",
        [job],
      ).isEmpty) {
        db.execute("UPDATE import_job SET phase='COMPLETE' WHERE id=?", [job]);
      }
      db.execute('COMMIT');
      return rows.length;
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  });
}

extension ManualImportMapping on LibraryRepository {
  Future<void> assignImportTarget(
    String job,
    int number,
    LibraryEntry target,
  ) => _run((db) {
    db.execute('BEGIN IMMEDIATE');
    try {
      if (db.select('SELECT phase FROM import_job WHERE id=?', [
            job,
          ]).single['phase'] !=
          'PREVIEW') {
        throw StateError('Import déjà confirmé.');
      }
      final actual = db.select(
        'SELECT * FROM local_library_entry WHERE id=? AND deleted=0',
        [target.id],
      );
      if (actual.isEmpty ||
          actual.single['local_revision'] != target.localRevision) {
        throw StateError('La fiche a changé.');
      }
      final source = db.select(
        'SELECT raw_json FROM import_row WHERE job_id=? AND row_number=?',
        [job, number],
      );
      if (source.isEmpty) throw StateError('Ligne introuvable.');
      final raw = jsonDecode(source.single['raw_json'] as String) as Map;
      if (raw['problem'] != null) {
        throw StateError(
          'Corrigez le mapping du fichier avant cette association.',
        );
      }
      db.execute(
        'UPDATE import_row SET selected=0 WHERE job_id=? AND target_id=?',
        [job, target.id],
      );
      db.execute(
        "UPDATE import_row SET target_id=?,expected_revision=?,state='EXISTING',message='Association choisie manuellement',selected=1 WHERE job_id=? AND row_number=?",
        [target.id, target.localRevision, job, number],
      );
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  });
}
