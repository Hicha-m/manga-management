import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:manga_management/imports/import_parser.dart';
import 'package:manga_management/imports/import_export.dart';
import 'package:manga_management/library/library_entry.dart';
import 'package:manga_management/library/library_repository.dart';
import 'package:sqlite3/sqlite3.dart';

ImportDocument parse(
  String text, {
  ImportOptions options = const ImportOptions(),
}) => ImportParser.parseSync(utf8.encode(text), options: options);
List<Map<String, Object?>> rows(String text) =>
    parse(text).rows.map((r) => r.toJson()).toList();
Future<String> stage(LibraryRepository repo, String text) =>
    repo.stageImport(parse(text).hash, 'test', rows(text));
Future<void> finish(LibraryRepository repo, String job) async {
  await repo.confirmImport(job);
  while (await repo.applyImportBatch(job) > 0) {}
}

void main() {
  test('TXT keeps first row; CSV quotes, BOM, null and zero are exact', () {
    final doc = parse('\uFEFF"Titre; premier";12,125\nDeuxième;0');
    expect(doc.rows.map((r) => r.title), ['Titre; premier', 'Deuxième']);
    expect(doc.rows.map((r) => r.progress), ['12.125', '0']);
    expect(parse('Titre;').rows.single.progress, isNull);
    expect(
      parse('title,chapter\n"Titre\nlong",2').rows.single.title,
      'Titre\nlong',
    );
    expect(() => parse('title;chapter\n"non fermé;2'), throwsFormatException);
    expect(parse('Titre;-1').rows.single.problem, isNotNull);
  });
  test(
    'known source URLs normalize without matching titles or media types',
    () {
      final doc = parse(
        'hid,title,type,read,mal,anilist,mangaupdates\na,Homonyme,Reading,20,https://myanimelist.net/manga/42/title,https://anilist.co/manga/55,https://www.mangaupdates.com/series/opaque',
      );
      expect(doc.rows.single.references, {
        'comick_hid': 'a',
        'mal_manga': '42',
        'anilist_manga': '55',
        'mangaupdates': 'opaque',
      });
      expect(doc.rows.single.type, WorkType.other);
      expect(doc.rows.single.status, ReadingStatus.reading);
    },
  );
  test('MAL manga reads user chapters; anime and XML entities are refused', () {
    final doc = parse(
      '<myanimelist><manga><manga_mangadb_id>7</manga_mangadb_id><manga_title>Titre</manga_title><manga_chapters>999</manga_chapters><my_read_chapters>3</my_read_chapters><my_status>Reading</my_status></manga></myanimelist>',
    );
    expect(doc.rows.single.progress, '3');
    expect(doc.rows.single.problem, isNull);
    expect(
      () => parse('<myanimelist><anime/></myanimelist>'),
      throwsFormatException,
    );
    expect(() => parse('<!DOCTYPE x><myanimelist/>'), throwsFormatException);
  });
  test('Comick numeric codes need explicit mapping and GDPR excludes profile', () {
    const data =
        '[{"type":1,"md_comics":{"id":"abc","title":"Titre"},"md_chapters":{"chap":"0"}}]';
    expect(parse(data).rows.single.problem, isNotNull);
    expect(
      parse(
        data,
        options: const ImportOptions(
          statusMapping: {'1': ReadingStatus.reading},
        ),
      ).rows.single.problem,
      isNull,
    );
    final doc = parse(
      '{"email":"private@example.test","ip":"private","lists":[{"series_id":7,"progress":3,"series_type":1}]}',
    );
    expect(doc.rows.single.problem, isNotNull);
    expect(jsonEncode(doc.rows.single.toJson()), isNot(contains('private')));
  });

  group('transactional imports', () {
    late Directory dir;
    late LibraryRepository repo;
    late String path;
    setUp(() async {
      dir = Directory.systemTemp.createTempSync('manga-import-');
      path = '${dir.path}/library.sqlite';
      repo = await LibraryRepository.open(path);
    });
    tearDown(() => dir.deleteSync(recursive: true));
    test('initial MAX retains immutable sources; later import preserves unless selected', () async {
      const text = 'title;chapter;mal\nTitre;20;42\nAutre titre;80;42';
      final job = await stage(repo, text);
      final preview = await repo.importPage(job);
      expect(jsonDecode(preview.first['raw_json'] as String)['progress'], '20');
      expect(preview.first['effective_progress'], '80');
      await finish(repo, job);
      expect((await repo.page()).entries.single.progress.toString(), '80');
      final next = await stage(repo, 'title;chapter;mal\nNouveau titre;20;42');
      await finish(repo, next);
      expect((await repo.page()).entries.single.progress.toString(), '80');
      final selected = await stage(
        repo,
        'title;chapter;mal\nNouveau titre;20;42',
      );
      await repo.selectImportRow(selected, 1, true);
      await finish(repo, selected);
      final entry = (await repo.page()).entries.single;
      expect(entry.progress.toString(), '20');
      expect(entry.title, 'Titre');
      final db = sqlite3.open(path);
      try {
        expect(
          db.select('SELECT count(*) n FROM outbox_operation').single['n'],
          2,
        );
      } finally {
        db.close();
      }
    });
    test(
      'same file has no duplicate; homonymous rows with no IDs remain distinct',
      () async {
        const text = 'Même titre;3\nMême titre;4';
        await finish(repo, await stage(repo, text));
        await finish(repo, await stage(repo, text));
        expect((await repo.page()).total, 2);
      },
    );
    test(
      'manual association preserves title/type/status and absent chapter',
      () async {
        final original = await repo.save(
          EntryDraft(
            title: 'Mon titre',
            type: WorkType.manhwa,
            status: ReadingStatus.reading,
            progress: Chapter.parse('30'),
          ),
        );
        final job = await stage(repo, 'Titre source;');
        await repo.assignImportTarget(job, 1, original);
        await finish(repo, job);
        final entry = (await repo.page()).entries.single;
        expect(entry.title, original.title);
        expect(entry.type, original.type);
        expect(entry.status, original.status);
        expect(entry.progress.toString(), '30');
      },
    );
    test('stale preview cannot overwrite newer manual edit', () async {
      final first = await stage(repo, 'title;chapter;mal\nTitre;30;42');
      await finish(repo, first);
      final original = (await repo.page()).entries.single;
      final job = await stage(repo, 'title;chapter;mal\nTitre;20;42');
      await repo.selectImportRow(job, 1, true);
      await repo.save(
        original.draft(progress: Chapter.parse('15')),
        original: original,
      );
      await finish(repo, job);
      expect((await repo.page()).entries.single.progress.toString(), '15');
      expect((await repo.importPage(job)).single['state'], 'REVIEW');
    });
    test('outbox failure rolls back whole batch including import markers; retry succeeds', () async {
      final job = await stage(repo, 'Un;1\nDeux;2');
      await repo.confirmImport(job);
      final db = sqlite3.open(path);
      db.execute(
        "CREATE TRIGGER fail_import BEFORE INSERT ON outbox_operation BEGIN SELECT RAISE(ABORT,'disk full'); END",
      );
      try {
        await expectLater(repo.applyImportBatch(job), throwsA(anything));
        expect((await repo.page()).total, 0);
        expect(
          (await repo.importPage(job))
              .every((r) => r['state'] == 'READY_CREATE'),
          isTrue,
        );
        db.execute('DROP TRIGGER fail_import');
      } finally {
        db.close();
      }
      await repo.applyImportBatch(job);
      expect((await repo.page()).total, 2);
    });
    test(
      'restart resumes only remaining rows with original confirmation time',
      () async {
        final text = List.generate(205, (i) => 'Titre $i;$i').join('\n');
        final job = await stage(repo, text);
        await repo.confirmImport(job);
        final timestamp = (await repo.importSummary(job))['confirmed_at'];
        expect(await repo.applyImportBatch(job), 100);
        await repo.cancelImport(job);
        repo = await LibraryRepository.open(path);
        await repo.resumeImport(job);
        while (await repo.applyImportBatch(job) > 0) {}
        expect((await repo.page()).total, 205);
        expect((await repo.importSummary(job))['confirmed_at'], timestamp);
        final db = sqlite3.open(path);
        try {
          expect(
            db.select('SELECT count(*) n FROM outbox_operation').single['n'],
            205,
          );
          expect(
            db
                .select('SELECT DISTINCT created_at FROM outbox_operation')
                .length,
            1,
          );
        } finally {
          db.close();
        }
      },
    );
    test('CSV export/reimport preserves IDs, types, null/zero, decimal and literal formula titles', () async {
      for (final value in [null, '0', '12.125']) {
        await repo.save(
          EntryDraft(
            title: '=Formule ${value ?? "inconnu"}',
            type: WorkType.manhua,
            status: ReadingStatus.paused,
            progress: Chapter.parse(value ?? ''),
          ),
        );
      }
      final csv = await exportLibraryCsv(repo);
      expect(csv, contains("'=Formule"));
      final doc = parse(csv);
      expect(doc.rows.every((r) => r.problem == null), isTrue);
      final copy = await LibraryRepository.open('${dir.path}/copy.sqlite');
      final job = await copy.stageImport(
        doc.hash,
        doc.format,
        doc.rows.map((r) => r.toJson()).toList(),
      );
      await finish(copy, job);
      final before = (await repo.page()).entries,
          after = (await copy.page()).entries;
      expect(after.map((r) => r.id).toSet(), before.map((r) => r.id).toSet());
      expect(
        after.map((r) => r.title).toSet(),
        before.map((r) => r.title).toSet(),
      );
      expect(after.map((r) => r.progress?.toString()).toSet(), {
        null,
        '0',
        '12.125',
      });
      expect(
        after.every(
          (r) => r.type == WorkType.manhua && r.status == ReadingStatus.paused,
        ),
        isTrue,
      );
    });
    test(
      'schema v2 migration preserves old projection and pending operations',
      () async {
        await repo.save(
          EntryDraft(
            title: 'Avant migration',
            type: WorkType.manga,
            status: ReadingStatus.reading,
            progress: Chapter.parse('30'),
          ),
        );
        final db = sqlite3.open(path);
        final raw = db
            .select('SELECT payload_json FROM outbox_operation')
            .single['payload_json'];
        for (final table in [
          'entry_details',
          'tracker_account',
          'tracker_state',
          'restored_import_provenance',
          'import_row',
          'import_job',
          'local_source_binding',
        ]) {
          db.execute('DROP TABLE $table');
        }
        db.execute('DROP INDEX entry_owner_recent');
        db.execute('DROP INDEX outbox_entity');
        db.userVersion = 2;
        db.close();
        repo = await LibraryRepository.open(path);
        expect((await repo.page()).entries.single.progress.toString(), '30');
        final check = sqlite3.open(path);
        try {
          expect(check.userVersion, 6);
          expect(
            check
                .select('SELECT payload_json FROM outbox_operation')
                .single['payload_json'],
            raw,
          );
        } finally {
          check.close();
        }
      },
    );
    test('10000 synthetic rows import in bounded batches and remain paged', () async {
      final watch = Stopwatch()..start();
      final text =
          'title;chapter;mal\n${List.generate(10000, (i) => 'Titre $i;${i % 100};${i + 1}').join('\n')}';
      final job = await stage(repo, text);
      await repo.confirmImport(job);
      var batches = 0;
      while (await repo.applyImportBatch(job) > 0) {
        batches++;
      }
      expect(batches, 100);
      expect((await repo.page()).total, 10000);
      expect((await repo.page()).entries.length, 50);
      expect((await repo.importPage(job)).length, 50);
      // One observed test run, not a phone latency or production memory guarantee.
      debugPrint(
        'Import 10000: ${watch.elapsedMilliseconds} ms; SQLite ${File(path).lengthSync()} bytes; RSS ${ProcessInfo.currentRss} bytes',
      );
    }, timeout: const Timeout(Duration(minutes: 3)));
  });
}
