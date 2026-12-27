part of 'library_repository.dart';

const _anilist = 'anilist';

class TrackerAccount {
  const TrackerAccount(this.userName, this.syncedAt);
  final String userName;
  final DateTime? syncedAt;
}

class TrackerReport {
  const TrackerReport({
    required this.created,
    required this.updated,
    required this.review,
    this.described = 0,
  });
  final int created, updated;

  /// Œuvres liées à plusieurs fiches : aucune n'est modifiée.
  final int review;

  /// Fiches dont la couverture ou les informations ont changé.
  final int described;
  bool get changed => created + updated > 0;
  bool get visible => changed || described > 0;
}

extension LibraryTrackers on LibraryRepository {
  Future<TrackerAccount?> trackerAccount() => _run((db) {
    final rows = db.select(
      'SELECT * FROM tracker_account WHERE provider=? AND enabled=1',
      [_anilist],
    );
    if (rows.isEmpty) return null;
    final synced = rows.single['synced_at'] as String?;
    return TrackerAccount(
      rows.single['user_name'] as String,
      synced == null ? null : DateTime.parse(synced),
    );
  });

  /// Changer de pseudo oublie l'état observé ; le même pseudo le retrouve,
  /// pour qu'une correction locale survive à une déconnexion.
  Future<void> connectTracker(String userName) => _run((db) {
    db.execute('BEGIN IMMEDIATE');
    try {
      final previous = db.select(
        'SELECT user_name FROM tracker_account WHERE provider=?',
        [_anilist],
      );
      if (previous.isNotEmpty &&
          (previous.single['user_name'] as String).toLowerCase() !=
              userName.toLowerCase()) {
        db.execute('DELETE FROM tracker_state WHERE provider=?', [_anilist]);
      }
      db.execute(
        '''INSERT INTO tracker_account VALUES(?,?,1,NULL)
ON CONFLICT(provider) DO UPDATE SET user_name=excluded.user_name,enabled=1,synced_at=NULL''',
        [_anilist, userName],
      );
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  });

  Future<void> disconnectTracker() => _run(
    (db) => db.execute(
      'UPDATE tracker_account SET enabled=0 WHERE provider=?',
      [_anilist],
    ),
  );

  /// Applique une liste AniList complète. Première rencontre d'une œuvre : la
  /// plus grande progression gagne. Ensuite, seul un changement distant plus
  /// récent que la dernière saisie locale du même champ est appliqué.
  Future<TrackerReport> applyTracker(
    String userName,
    List<RemoteReading> readings,
  ) => _run((db) {
    db.execute('BEGIN IMMEDIATE');
    try {
      final account = db.select(
        'SELECT user_name FROM tracker_account WHERE provider=? AND enabled=1',
        [_anilist],
      );
      if (account.isEmpty || account.single['user_name'] != userName) {
        db.execute('ROLLBACK');
        return const TrackerReport(created: 0, updated: 0, review: 0);
      }
      var created = 0, updated = 0, review = 0, described = 0;
      for (final reading in readings) {
        switch (_applyReading(db, reading)) {
          case _Outcome.created:
            created++;
          case _Outcome.updated:
            updated++;
          case _Outcome.review:
            review++;
          case _Outcome.unchanged:
        }
        final bound = db.select(
          'SELECT entity_id FROM local_source_binding WHERE namespace=? AND external_id=?',
          ['anilist_manga', '${reading.mediaId}'],
        ).firstOrNull;
        if (bound != null &&
            _describe(db, bound['entity_id'] as String, reading.details)) {
          described++;
        }
      }
      db.execute('UPDATE tracker_account SET synced_at=? WHERE provider=?', [
        DateTime.now().toUtc().toIso8601String(),
        _anilist,
      ]);
      db.execute('COMMIT');
      return TrackerReport(
        created: created,
        updated: updated,
        review: review,
        described: described,
      );
    } catch (_) {
      if (!db.autocommit) db.execute('ROLLBACK');
      rethrow;
    }
  });
}

/// Renvoie true si les informations affichées ont changé.
bool _describe(Database db, String id, EntryDetails details) {
  final json = jsonEncode(details.toJson());
  if (json == '{}') return false;
  db.execute(
    '''INSERT INTO entry_details VALUES(?,?,?) ON CONFLICT(entity_id) DO UPDATE
SET details_json=excluded.details_json,other_titles=excluded.other_titles WHERE details_json<>excluded.details_json''',
    [id, json, details.otherTitles.join('\n')],
  );
  return db.updatedRows > 0;
}

enum _Outcome { created, updated, unchanged, review }

/// Fiches portant ces identifiants. Les associations explicites priment sur
/// l'identifiant dérivé, qui sert quand la fiche vient d'un autre appareil.
Set<String> _entriesFor(Database db, Map<String, String> references) {
  final bound = <String>{
    for (final ref in references.entries)
      for (final row in db.select(
        'SELECT entity_id FROM local_source_binding WHERE namespace=? AND external_id=?',
        [ref.key, ref.value],
      ))
        row['entity_id'] as String,
  };
  if (bound.isNotEmpty) return bound;
  return {
    for (final ref in references.entries)
      if (db.select('SELECT 1 FROM local_library_entry WHERE id=?', [
        _derivedEntry(ref.key, ref.value),
      ]).isNotEmpty)
        _derivedEntry(ref.key, ref.value),
  };
}

void _bind(Database db, Map<String, String> references, String id) {
  for (final ref in references.entries) {
    db.execute('INSERT OR IGNORE INTO local_source_binding VALUES(?,?,?)', [
      ref.key,
      ref.value,
      id,
    ]);
  }
}

DateTime? _lastLocalChange(Database db, String id, String field) {
  final rows = db.select(
    'SELECT created_at,changed_json FROM outbox_operation WHERE entity_id=? ORDER BY device_seq DESC',
    [id],
  );
  for (final row in rows) {
    // Opérations antérieures à changed_json : prudence, tout est réputé modifié.
    final changes = row['changed_json'] == null
        ? null
        : jsonDecode(row['changed_json'] as String) as Map;
    if (changes == null || changes.containsKey(field)) {
      return DateTime.parse(row['created_at'] as String);
    }
  }
  return null;
}

_Outcome _applyReading(Database db, RemoteReading reading) {
  final key = '${reading.mediaId}';
  // Même ordre de priorité que les imports : deux appareils créent la même fiche.
  final references = {
    if (reading.malId != null) 'mal_manga': '${reading.malId}',
    'anilist_manga': key,
  };
  final seen = db.select(
    'SELECT * FROM tracker_state WHERE provider=? AND external_id=?',
    [_anilist, key],
  ).firstOrNull;
  if (seen != null &&
      seen['progress'] == reading.progress &&
      seen['status'] == reading.status.code) {
    return _Outcome.unchanged;
  }

  final candidates = _entriesFor(db, references);
  final live = [
    for (final id in candidates)
      ...db.select(
        'SELECT * FROM local_library_entry WHERE id=? AND deleted=0',
        [id],
      ),
  ];
  // Pas mémorisé : le cas est réexaminé quand l'utilisateur a corrigé ses fiches.
  if (live.length > 1) return _Outcome.review;

  final progress = Chapter.fromMilli(reading.progress * 1000);
  var outcome = _Outcome.unchanged;
  if (candidates.isEmpty) {
    final id = _derivedEntry(references.keys.first, references.values.first);
    _saveDraft(
      db,
      EntryDraft(
        title: reading.title,
        type: reading.type,
        status: reading.status,
        progress:
            reading.progress == 0 && reading.status == ReadingStatus.planned
            ? null
            : progress,
      ),
      operationId: const Uuid().v4(),
      entityId: id,
      modifiedAt: reading.updatedAt,
    );
    _bind(db, references, id);
    outcome = _Outcome.created;
  } else if (live.isNotEmpty) {
    final original = LibraryEntry.fromMap(live.single);
    final ReadingStatus status;
    final Chapter? chapter;
    final DateTime? modifiedAt;
    if (seen == null) {
      final ahead = reading.progress * 1000 > (original.progress?.milli ?? 0);
      status = ahead ? reading.status : original.status;
      chapter = ahead ? progress : original.progress;
      modifiedAt = null;
    } else {
      bool wins(String field) {
        final remote = reading.updatedAt;
        if (remote == null || seen[field] == _remoteField(reading, field)) {
          return false;
        }
        final local = _lastLocalChange(db, original.id, field);
        return local == null || remote.isAfter(local);
      }

      status = wins('status') ? reading.status : original.status;
      chapter = wins('progress') ? progress : original.progress;
      modifiedAt = reading.updatedAt;
    }
    if (status != original.status ||
        chapter?.milli != original.progress?.milli) {
      _saveDraft(
        db,
        EntryDraft(
          title: original.title,
          type: original.type,
          status: status,
          progress: chapter,
        ),
        original: original,
        operationId: const Uuid().v4(),
        modifiedAt: modifiedAt,
      );
      outcome = _Outcome.updated;
    }
    _bind(db, references, original.id);
  }
  // Une fiche supprimée ici reste supprimée ; son état distant est mémorisé.
  db.execute(
    '''INSERT INTO tracker_state VALUES(?,?,?,?)
ON CONFLICT(provider,external_id) DO UPDATE SET progress=excluded.progress,status=excluded.status''',
    [_anilist, key, reading.progress, reading.status.code],
  );
  return outcome;
}

Object _remoteField(RemoteReading reading, String field) =>
    field == 'progress' ? reading.progress : reading.status.code;

extension CatalogEntries on LibraryRepository {
  /// Fiche déjà présente pour cette œuvre du catalogue, s'il y en a une.
  Future<LibraryEntry?> entryForReferences(Map<String, String> references) =>
      _run((db) {
        for (final id in _entriesFor(db, references)) {
          final rows = db.select(
            'SELECT * FROM local_library_entry WHERE id=? AND deleted=0',
            [id],
          );
          if (rows.isNotEmpty) return LibraryEntry.fromMap(rows.single);
        }
        return null;
      });

  /// Crée une fiche liée au catalogue, pour que le tracker la retrouve.
  Future<LibraryEntry> createFromCatalog(
    EntryDraft draft,
    Map<String, String> references, {
    EntryDetails details = const EntryDetails(),
  }) => _run((db) {
    db.execute('BEGIN IMMEDIATE');
    try {
      final known = _entriesFor(db, references);
      for (final id in known) {
        if (db.select(
          'SELECT 1 FROM local_library_entry WHERE id=? AND deleted=0',
          [id],
        ).isNotEmpty) {
          throw StateError('Cette œuvre est déjà dans la bibliothèque.');
        }
      }
      final operation = const Uuid().v4();
      // Une fiche supprimée garde son identité : la nouvelle en prend une autre.
      final id = known.isEmpty && references.isNotEmpty
          ? _derivedEntry(references.keys.first, references.values.first)
          : operation;
      final entry = _saveDraft(db, draft, operationId: operation, entityId: id);
      for (final ref in references.entries) {
        db.execute(
          'INSERT OR REPLACE INTO local_source_binding VALUES(?,?,?)',
          [ref.key, ref.value, id],
        );
      }
      _describe(db, id, details);
      db.execute('COMMIT');
      return entry;
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  });
}
