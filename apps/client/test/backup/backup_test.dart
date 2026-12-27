import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manga_management/backup/backup_format.dart';
import 'package:manga_management/imports/import_parser.dart';
import 'package:manga_management/library/library_entry.dart';
import 'package:manga_management/library/library_repository.dart';
import 'package:sqlite3/sqlite3.dart';

Future<String> stage(LibraryRepository repo, String data) async {
  final doc = await ImportParser.parse(utf8.encode(data));
  return repo.stageImport(
    doc.hash,
    doc.format,
    doc.rows.map((r) => r.toJson()).toList(),
    backupBytes: doc.backupBytes,
  );
}

Future<void> finish(LibraryRepository repo, String job) async {
  await repo.confirmImport(job);
  while (await repo.applyImportBatch(job) > 0) {}
}

EntryDraft draft(
  String title,
  String? progress, {
  WorkType type = WorkType.manhwa,
  ReadingStatus status = ReadingStatus.reading,
}) => EntryDraft(
  title: title,
  type: type,
  status: status,
  progress: Chapter.parse(progress ?? ''),
);
String mutateFile(
  String archive,
  String name,
  List<Object?> Function(List<Object?>) mutate,
) {
  final data = jsonDecode(archive) as Map;
  final raw = data['files'][name] as String;
  final rows = raw.isEmpty
      ? <Object?>[]
      : const LineSplitter().convert(raw).map(jsonDecode).toList();
  final changedRows = mutate(rows);
  final changed = changedRows.map(jsonEncode).join('\n');
  data['files'][name] = changed;
  final record = (data['manifest']['files'] as List).singleWhere(
    (f) => f['name'] == name,
  );
  record['rows'] = changedRows.length;
  record['bytes'] = utf8.encode(changed).length;
  record['sha256'] = sha256.convert(utf8.encode(changed)).toString();
  return jsonEncode(data);
}

void main() {
  late Directory dir;
  late LibraryRepository source, target;
  setUp(() async {
    dir = Directory.systemTemp.createTempSync('manga-backup-');
    source = await LibraryRepository.open('${dir.path}/source.sqlite');
    target = await LibraryRepository.open('${dir.path}/target.sqlite');
  });
  tearDown(() => dir.deleteSync(recursive: true));
  test('portable snapshot restores UUIDs, Unicode, null/zero/decimal and source aliases without credentials', () async {
    await source.save(draft('Œuvre inconnue', null));
    await source.save(draft('Zéro', '0'));
    await source.save(draft('=Titre;原作', '12.125'));
    final original = (await source.page()).entries.first;
    final db = sqlite3.open(source.path);
    db.execute('INSERT INTO local_source_binding VALUES(?,?,?)', [
      'mal_manga',
      '42',
      original.id,
    ]);
    db.execute('INSERT INTO local_source_binding VALUES(?,?,?)', [
      'mal_manga',
      '43',
      original.id,
    ]);
    db.execute(
      "UPDATE outbox_operation SET wire_json='SYNTHETIC_TOKEN_NEVER_EXPORT'",
    );
    db.close();
    final backup = await source.exportPrivateBackup();
    expect(backup, isNot(contains('SYNTHETIC_TOKEN_NEVER_EXPORT')));
    expect(backup, isNot(contains('device_seq')));
    expect(backup, isNot(contains('device_id')));
    final decoded = BackupFormat.decode(utf8.encode(backup));
    expect(decoded.entries.length, 3);
    final job = await stage(target, backup);
    expect((await target.page()).total, 0);
    await finish(target, job);
    final before = (await source.page()).entries,
        after = (await target.page()).entries;
    expect(after.map((e) => e.id).toSet(), before.map((e) => e.id).toSet());
    expect(after.map((e) => e.progress?.toString()).toSet(), {
      null,
      '0',
      '12.125',
    });
    expect(
      after.map((e) => e.title).toSet(),
      before.map((e) => e.title).toSet(),
    );
    final restored = sqlite3.open(target.path);
    try {
      expect(
        restored
            .select(
              'SELECT external_id FROM local_source_binding WHERE namespace=? ORDER BY external_id',
              ['mal_manga'],
            )
            .map((r) => r['external_id']),
        ['42', '43'],
      );
      expect(
        restored.select('SELECT count(*) n FROM outbox_operation').single['n'],
        3,
      );
      expect(
        restored
            .select(
              'SELECT device_seq FROM outbox_operation ORDER BY device_seq',
            )
            .map((r) => r['device_seq']),
        [1, 2, 3],
      );
    } finally {
      restored.close();
    }
  });
  test('account origin is informational; existing target values require explicit selection', () async {
    await source.bindAccount(
      '11111111-1111-4111-8111-111111111111',
      'https://source.example.test',
    );
    await target.bindAccount(
      '22222222-2222-4222-8222-222222222222',
      'https://target.example.test',
    );
    final entry = await source.save(draft('Source', '20'));
    final backup = await source.exportPrivateBackup();
    await finish(target, await stage(target, backup));
    var current = (await target.page()).entries.single;
    await target.save(draft('Titre cible', '80'), original: current);
    await finish(target, await stage(target, backup));
    expect((await target.page()).entries.single.progress.toString(), '80');
    final selected = await stage(target, backup);
    await target.selectImportRow(selected, 1, true);
    await finish(target, selected);
    current = (await target.page()).entries.single;
    expect(current.id, entry.id);
    expect(current.title, 'Source');
    expect(current.progress.toString(), '20');
    final again = await target.exportPrivateBackup();
    expect(BackupFormat.decode(utf8.encode(again)).manifest['origin'], {
      'kind': 'ACCOUNT',
      'account_id': '22222222-2222-4222-8222-222222222222',
      'server': 'https://target.example.test',
    });
  });
  test('selected restore can recover unknown chapter and original type/status/title', () async {
    await source.save(
      draft('Avant', null, type: WorkType.manga, status: ReadingStatus.paused),
    );
    final backup = await source.exportPrivateBackup();
    await finish(target, await stage(target, backup));
    final entry = (await target.page()).entries.single;
    await target.save(draft('Après', '0'), original: entry);
    final job = await stage(target, backup);
    await target.selectImportRow(job, 1, true);
    await finish(target, job);
    final restored = (await target.page()).entries.single;
    expect(restored.progress, isNull);
    expect(restored.type, WorkType.manga);
    expect(restored.title, 'Avant');
    expect(restored.status, ReadingStatus.paused);
  });
  test('corruption, unsupported versions, unexpected files, count mismatch and oversized input refuse all writes', () async {
    await source.save(draft('Titre', '30'));
    final backup = await source.exportPrivateBackup();
    final data = jsonDecode(backup) as Map;
    final corrupt = jsonDecode(backup) as Map;
    corrupt['files']['library.jsonl'] += ' ';
    final future = jsonDecode(backup) as Map;
    future['manifest']['schema_version'] = 99;
    final traversal = jsonDecode(backup) as Map;
    traversal['files']['../credentials'] = 'x';
    final count = jsonDecode(backup) as Map;
    count['manifest']['files'][0]['rows'] = 2;
    for (final candidate in [
      jsonEncode(corrupt),
      jsonEncode(future),
      jsonEncode(traversal),
      jsonEncode(count),
    ]) {
      await expectLater(stage(target, candidate), throwsFormatException);
    }
    expect(
      () =>
          BackupFormat.decode(List<int>.filled(BackupFormat.maxBytes + 1, 32)),
      throwsFormatException,
    );
    expect(data['format'], BackupFormat.name);
    expect((await target.importJobs()), isEmpty);
    expect((await target.page()).total, 0);
  });
  test('valid checksum does not bypass schema, identity, type or source validation', () async {
    await source.save(draft('Titre', '20'));
    final backup = await source.exportPrivateBackup();
    final malformed = <String>[
      mutateFile(backup, 'library.jsonl', (rows) => [...rows, ...rows]),
      mutateFile(backup, 'library.jsonl', (rows) {
        final row = Map<String, Object?>.from(rows.single as Map);
        row['type'] = 'ANIME';
        return [row];
      }),
      mutateFile(backup, 'library.jsonl', (rows) {
        final row = Map<String, Object?>.from(rows.single as Map);
        row['progress'] = '-1';
        return [row];
      }),
      mutateFile(
        backup,
        'sources.jsonl',
        (_) => [
          {
            'namespace': 'mal_manga',
            'external_id': '42',
            'entity_id': 'missing',
          },
        ],
      ),
    ];
    for (final archive in malformed) {
      await expectLater(stage(target, archive), throwsFormatException);
    }
    expect(await target.importJobs(), isEmpty);
  });
  test('archived provenance survives restore and subsequent backup without replaying its jobs', () async {
    final import = await stage(
      source,
      'title;chapter;mal\nImport initial;30;42',
    );
    await finish(source, import);
    final backup = await source.exportPrivateBackup();
    final before = BackupFormat.decode(utf8.encode(backup));
    expect(const LineSplitter().convert(before.provenance).length, 1);
    final job = await stage(target, backup);
    await finish(target, job);
    expect((await target.importJobs()).length, 1);
    final exported = BackupFormat.decode(
      utf8.encode(await target.exportPrivateBackup()),
    );
    expect(exported.provenance, contains('Import initial'));
    expect(exported.provenance, contains(import));
    final db = sqlite3.open(target.path);
    try {
      expect(
        db.select('SELECT count(*) n FROM outbox_operation').single['n'],
        1,
      );
      expect(
        db
            .select('SELECT count(*) n FROM restored_import_provenance')
            .single['n'],
        1,
      );
    } finally {
      db.close();
    }
    await finish(target, await stage(target, backup));
    final checked = sqlite3.open(target.path);
    try {
      expect(
        checked
            .select('SELECT count(*) n FROM restored_import_provenance')
            .single['n'],
        1,
      );
      expect(
        checked.select('SELECT count(*) n FROM outbox_operation').single['n'],
        1,
      );
    } finally {
      checked.close();
    }
  });
  test('restore never resurrects a deleted target and detects stale selected preview', () async {
    await source.save(draft('Titre', '20'));
    final backup = await source.exportPrivateBackup();
    await finish(target, await stage(target, backup));
    final original = (await target.page()).entries.single;
    final stale = await stage(target, backup);
    await target.selectImportRow(stale, 1, true);
    await target.save(
      original.draft(progress: Chapter.parse('10')),
      original: original,
    );
    await finish(target, stale);
    expect((await target.importPage(stale)).single['state'], 'REVIEW');
    expect((await target.page()).entries.single.progress.toString(), '10');
    await target.delete((await target.page()).entries.single);
    final deleted = await stage(target, backup);
    await finish(target, deleted);
    expect((await target.page()).total, 0);
    expect((await target.importPage(deleted)).single['state'], 'REVIEW');
  });
  test(
    'restore batch failure rolls back values, bindings, markers and sequence',
    () async {
      await finish(
        source,
        await stage(source, 'title;chapter;mal\nPremier;1;42\nSecond;2;43'),
      );
      final job = await stage(target, await source.exportPrivateBackup());
      await target.confirmImport(job);
      final db = sqlite3.open(target.path);
      db.execute(
        "CREATE TRIGGER fail_restore BEFORE INSERT ON outbox_operation BEGIN SELECT RAISE(ABORT,'disk full'); END",
      );
      try {
        await expectLater(target.applyImportBatch(job), throwsA(anything));
        expect((await target.page()).total, 0);
        expect(
          db.select('SELECT count(*) n FROM local_source_binding').single['n'],
          0,
        );
        expect(
          db.select('SELECT next_seq FROM local_profile').single['next_seq'],
          1,
        );
        expect(
          (await target.importPage(job))
              .every((r) => r['state'] == 'READY_CREATE'),
          isTrue,
        );
        db.execute('DROP TRIGGER fail_restore');
      } finally {
        db.close();
      }
      await target.applyImportBatch(job);
      expect((await target.page()).total, 2);
    },
  );
  test(
    'migration v3 to v4 preserves pending operations byte for byte',
    () async {
      await source.save(draft('Avant migration', '30'));
      final db = sqlite3.open(source.path);
      final payload = db
          .select('SELECT payload_json FROM outbox_operation')
          .single['payload_json'];
      db.execute('DROP TABLE restored_import_provenance');
      db.execute('DROP TABLE entry_details');
      db.execute('DROP TABLE tracker_account');
      db.execute('DROP TABLE tracker_state');
      db.execute('DROP INDEX entry_owner_recent');
      db.execute('DROP INDEX outbox_entity');
      db.userVersion = 3;
      db.close();
      source = await LibraryRepository.open(source.path);
      final check = sqlite3.open(source.path);
      try {
        expect(check.userVersion, 6);
        expect(
          check
              .select('SELECT payload_json FROM outbox_operation')
              .single['payload_json'],
          payload,
        );
      } finally {
        check.close();
      }
      expect((await source.page()).entries.single.progress.toString(), '30');
    },
  );
  test('10000 entries backup and restore in batches, with interruption and fresh device sequences', () async {
    final seed = sqlite3.open(source.path);
    final profile = seed
        .select('SELECT profile_id FROM local_profile')
        .single['profile_id'];
    seed.execute('BEGIN');
    final insert = seed.prepare(
      'INSERT INTO local_library_entry(id,profile_id,title,type,status,progress_milli,local_revision,updated_at) VALUES(?,?,?,\'MANGA\',\'READING\',?,1,\'2026-01-01T00:00:00Z\')',
    );
    for (var i = 0; i < 10000; i++) {
      insert.execute([
        '00000000-0000-4000-8000-${i.toString().padLeft(12, '0')}',
        profile,
        'Sauvegarde $i',
        i * 1000,
      ]);
    }
    insert.close();
    seed.execute('COMMIT');
    seed.close();
    final watch = Stopwatch()..start();
    final backup = await source.exportPrivateBackup();
    final exportMs = watch.elapsedMilliseconds;
    final job = await stage(target, backup);
    await target.confirmImport(job);
    expect(await target.applyImportBatch(job), 100);
    await target.cancelImport(job);
    target = await LibraryRepository.open(target.path);
    await target.resumeImport(job);
    var remaining = 0;
    while (await target.applyImportBatch(job) > 0) {
      remaining++;
    }
    expect(remaining, 99);
    expect((await target.page()).total, 10000);
    expect((await target.page()).entries.length, 50);
    expect((await target.importSummary(job))['phase'], 'COMPLETE');
    debugPrint(
      'Backup 10000: export $exportMs ms; total ${watch.elapsedMilliseconds} ms; archive ${utf8.encode(backup).length} bytes; RSS ${ProcessInfo.currentRss} bytes',
    );
  }, timeout: const Timeout(Duration(minutes: 3)));
}
