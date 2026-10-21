import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:manga_management/library/library_entry.dart';
import 'package:manga_management/library/title_search.dart';
import 'package:manga_management/library/library_repository.dart';
import 'package:sqlite3/sqlite3.dart';

EntryDraft draft(String? chapter, {String title = 'Lecture test'}) =>
    EntryDraft(
      title: title,
      type: WorkType.manhwa,
      status: ReadingStatus.reading,
      progress: Chapter.parse(chapter ?? ''),
    );

void main() {
  late Directory directory;
  late String path;
  late LibraryRepository repo;
  setUp(() async {
    directory = Directory.systemTemp.createTempSync('manga-library-test-');
    path = '${directory.path}/library.sqlite';
    repo = await LibraryRepository.open(path);
  });
  tearDown(() => directory.deleteSync(recursive: true));

  test('30 → 20 persists on reopening; outbox and sequence survive', () async {
    final original = await repo.save(draft('30'));
    await repo.save(draft('20'), original: original);
    final reopened = await LibraryRepository.open(path);
    expect((await reopened.page()).entries.single.progress.toString(), '20');
    final db = sqlite3.open(path);
    try {
      final operations = db.select(
        'SELECT * FROM outbox_operation ORDER BY device_seq',
      );
      expect(operations.length, 2);
      expect(operations.map((r) => r['device_seq']), [1, 2]);
      expect(
        db.select('SELECT next_seq FROM local_profile').single['next_seq'],
        3,
      );
      for (final row in operations) {
        expect(
          row['payload_hash'],
          sha256.convert(utf8.encode(row['payload_json'] as String)).toString(),
        );
      }
      expect(
        (jsonDecode(operations.last['payload_json'] as String)
            as Map)['progress'],
        '20',
      );
    } finally {
      db.close();
    }
  });

  test(
    'unknown, zero and fractional chapters stay distinct and exact',
    () async {
      final unknown = await repo.save(draft(null, title: 'Inconnu'));
      final zero = await repo.save(draft('0', title: 'Zéro'));
      final decimal = await repo.save(draft('12,125', title: 'Décimal'));
      expect(unknown.progress, isNull);
      expect(zero.progress!.milli, 0);
      expect(decimal.progress.toString(), '12.125');
      final changed = await repo.save(draft('0'), original: decimal);
      final cleared = await repo.save(draft(null), original: changed);
      expect(cleared.progress, isNull);
      for (final invalid in ['-1', '1.0001', '1e3', '1000000000', 'NaN']) {
        expect(() => Chapter.parse(invalid), throwsFormatException);
      }
      expect(Chapter.parse('999999999.999')!.milli, Chapter.maxMilli);
    },
  );

  test('outbox failure rolls projection and device sequence back', () async {
    final original = await repo.save(draft('30'));
    final db = sqlite3.open(path);
    try {
      db.execute(
        '''CREATE TRIGGER simulate_full_disk BEFORE INSERT ON outbox_operation
BEGIN SELECT RAISE(ABORT, 'simulated write failure'); END''',
      );
      await expectLater(
        repo.save(draft('20'), original: original),
        throwsA(anything),
      );
      expect((await repo.page()).entries.single.progress.toString(), '30');
      expect(
        db.select('SELECT count(*) AS n FROM outbox_operation').single['n'],
        1,
      );
      expect(
        db.select('SELECT next_seq FROM local_profile').single['next_seq'],
        2,
      );
    } finally {
      db.close();
    }
  });

  test(
    'same operation retries once; different payload and stale edits fail',
    () async {
      const op = '9d5b9a7c-84ef-4abc-b785-a22488910dd3';
      final original = await repo.save(draft('30'), operationId: op);
      final retry = await repo.save(draft('30'), operationId: op);
      expect(retry.id, original.id);
      expect((await repo.page()).total, 1);
      await expectLater(
        repo.save(draft('20'), operationId: op),
        throwsStateError,
      );
      await repo.save(draft('20'), original: original);
      await expectLater(
        repo.save(draft('80'), original: original),
        throwsStateError,
      );
      expect((await repo.page()).entries.single.progress.toString(), '20');
    },
  );

  test('newer local schema is refused without changing stored data', () async {
    await repo.save(draft('20'));
    final db = sqlite3.open(path);
    db.userVersion = 999;
    db.close();
    await expectLater(LibraryRepository.open(path), throwsStateError);
    final check = sqlite3.open(path);
    try {
      expect(check.userVersion, 999);
      expect(
        check.select('SELECT count(*) AS n FROM outbox_operation').single['n'],
        1,
      );
    } finally {
      check.close();
    }
  });

  test(
    '10000 entries are read in bounded pages, not merged by title',
    () async {
      final db = sqlite3.open(path);
      try {
        final owner = db
            .select('SELECT profile_id FROM local_profile')
            .single['profile_id'];
        db.execute('BEGIN');
        final statement = db.prepare('''INSERT INTO local_library_entry
(id, profile_id, title, type, status, local_revision, updated_at)
VALUES (?, ?, ?, 'MANGA', 'PLANNED', 1, '2026-10-20T00:00:00Z')''');
        for (var i = 0; i < 10000; i++) {
          statement.execute(['fixture-$i', owner, 'Œuvre ${i ~/ 2}']);
        }
        statement.close();
        db.execute('COMMIT');
      } finally {
        db.close();
      }
      final clock = Stopwatch()..start();
      final first = await repo.page();
      clock.stop();
      final second = await repo.page(before: first.entries.last.position);
      expect(first.total, 10000);
      expect(first.entries.length, 50);
      expect(first.hasMore, isTrue);
      expect(second.entries.length, 50);
      expect(
        first.entries
            .map((e) => e.id)
            .toSet()
            .intersection(second.entries.map((e) => e.id).toSet()),
        isEmpty,
      );
      // A local diagnostic, not a calibrated production SLA.
      debugPrint(
        'SQLite 10000 entries / first 50: ${clock.elapsedMilliseconds} ms',
      );
      expect(() => repo.page(limit: 10000), throwsArgumentError);
    },
  );

  test('accent folding searches variants while retaining original titles and homonyms', () async {
    final first = await repo.save(draft('30', title: 'Épée du héros'));
    final second = await repo.save(
      draft('20', title: 'E\u0301pe\u0301e du he\u0301ros'),
    );
    final before = sqlite3.open(path);
    final payloads = before
        .select('SELECT payload_json FROM outbox_operation ORDER BY device_seq')
        .map((r) => r['payload_json'])
        .toList();
    before.close();
    final results = await repo.page(query: 'EPEE DU HEROS');
    expect(results.total, 2);
    expect(results.entries.map((e) => e.id).toSet(), {first.id, second.id});
    expect(results.entries.map((e) => e.title).toSet(), {
      first.title,
      second.title,
    });
    final after = sqlite3.open(path);
    try {
      expect(
        after
            .select(
              'SELECT payload_json FROM outbox_operation ORDER BY device_seq',
            )
            .map((r) => r['payload_json'])
            .toList(),
        payloads,
      );
    } finally {
      after.close();
    }
  });
  test('ligatures, typographic punctuation and width fold without losing sequel suffixes', () async {
    await repo.save(draft('1', title: 'L’Œuvre — Ｐａｒｔ ２'));
    await repo.save(draft('2', title: 'L’Œuvre — Part 3'));
    final found = await repo.page(query: "l'oeuvre - part 2");
    expect(found.total, 1);
    expect(found.entries.single.title, 'L’Œuvre — Ｐａｒｔ ２');
    expect((await repo.page(query: 'part 3')).total, 1);
    expect(foldTitleForSearch('原作 ガ ガイド'), '原作 ガ ガイド');
    expect(foldTitleForSearch('Straße'), 'strasse');
  });
  test(
    'normalized query still escapes SQL wildcards and excludes deleted entries',
    () async {
      final original = await repo.save(draft('1', title: 'Épée 100%_test'));
      await repo.save(draft('2', title: 'Épée 10000 test'));
      expect((await repo.page(query: 'epee 100％＿test')).total, 1);
      await repo.delete(original);
      expect((await repo.page(query: 'epee 100％＿test')).total, 0);
      expect(() => repo.page(query: 'x' * 301), throwsFormatException);
    },
  );
  test('normalized search p95 on 10000 seeded entries remains paged', () async {
    final db = sqlite3.open(path);
    final owner = db
        .select('SELECT profile_id FROM local_profile')
        .single['profile_id'];
    db.execute('BEGIN');
    final insert = db.prepare(
      "INSERT INTO local_library_entry(id,profile_id,title,type,status,local_revision,updated_at) VALUES(?,?,?,'MANGA','PLANNED',1,'2026-01-01T00:00:00Z')",
    );
    for (var i = 0; i < 10000; i++) {
      insert.execute([
        'search-$i',
        owner,
        'Épopée du héros ${i % 100} — Part ${i % 3}',
      ]);
    }
    insert.close();
    db.execute('COMMIT');
    db.close();
    await repo.page(
      query: 'epopee',
    ); // Warm one query; each measured query includes isolate/connection costs.
    final samples = <int>[];
    for (var i = 0; i < 20; i++) {
      final watch = Stopwatch()..start();
      final page = await repo.page(query: 'epopee du heros 42');
      samples.add(watch.elapsedMicroseconds);
      expect(page.total, 100);
      expect(page.entries.length, 50);
      expect(page.hasMore, isTrue);
    }
    samples.sort();
    debugPrint(
      'Normalized title search 10000 / 20 warm samples: p95 ${(samples[18] / 1000).toStringAsFixed(2)} ms; max ${(samples.last / 1000).toStringAsFixed(2)} ms; RSS ${ProcessInfo.currentRss} bytes',
    );
    final a = await repo.page(query: 'epopee du heros 42');
    final b = await repo.page(
      query: 'epopee du heros 42',
      before: a.entries.last.position,
    );
    expect(
      a.entries
          .map((e) => e.id)
          .toSet()
          .intersection(b.entries.map((e) => e.id).toSet()),
      isEmpty,
    );
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('search treats SQL wildcards as literal characters', () async {
    await repo.save(draft('1', title: '100%_test'));
    await repo.save(draft('2', title: '10000 test'));
    expect((await repo.page(query: '%_')).total, 1);
    expect((await repo.page(query: "' OR 1=1 --")).total, 0);
  });
}
