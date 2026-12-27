import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:manga_management/library/library_entry.dart';
import 'package:manga_management/library/library_repository.dart';
import 'package:sqlite3/sqlite3.dart';

EntryDraft draft(String title, String? progress) => EntryDraft(
  title: title,
  type: WorkType.manga,
  status: ReadingStatus.reading,
  progress: Chapter.parse(progress ?? ''),
);
Map<String, Object?> projection(String id, String progress, String revision) =>
    {
      'id': id,
      'title': 'Synthetic',
      'type': 'MANGA',
      'status': 'READING',
      'progress': progress,
      'revision': revision,
      'updated_at': '2026-10-21T00:00:00Z',
      'deleted_at': null,
    };

void main() {
  late Directory directory;
  late LibraryRepository repo;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('manga-sync-');
    repo = await LibraryRepository.open('${directory.path}/a.sqlite');
  });
  tearDown(() async => directory.delete(recursive: true));

  test(
    'wire payloads and dates survive retries and original version-1 operations',
    () async {
      final entry = await repo.save(draft('Synthetic', '80'));
      await repo.save(draft('Synthetic', '20'), original: entry);
      final db = sqlite3.open(repo.path);
      db.execute(
        'UPDATE outbox_operation SET changed_json=NULL',
      ); // Version-1 staged snapshots.
      final originalDates = db
          .select('SELECT created_at FROM outbox_operation ORDER BY device_seq')
          .map((r) => r['created_at'])
          .toList();
      db.close();
      final first = await repo.pendingOperations();
      final again = await (await LibraryRepository.open(repo.path))
          .pendingOperations();
      expect(first, again);
      expect(first[1]['payload'], {'progress': '20'});
      expect(first.map((e) => e['client_modified_at']).toList(), originalDates);
    },
  );

  test('server pull replays local edits, acknowledgments do not regress newer base', () async {
    final entry = await repo.save(draft('Synthetic', '80'));
    var ops = await repo.pendingOperations();
    await repo.acknowledge([
      {
        'operation_id': ops.single['operation_id'],
        'status': 'APPLIED',
        'projection': projection(entry.id, '80', '1'),
      },
    ]);
    final current = (await repo.page()).entries.single;
    await repo.save(draft('Synthetic', '20'), original: current);
    ops = await repo.pendingOperations();
    await repo.applyFeed([
      {'projection': projection(entry.id, '90', '10')},
    ], 'cursor-10');
    expect((await repo.page()).entries.single.progress.toString(), '20');
    await repo.acknowledge([
      {
        'operation_id': ops.single['operation_id'],
        'status': 'IGNORED_OLDER',
        'projection': projection(entry.id, '80', '5'),
      },
    ]);
    expect((await repo.page()).entries.single.progress.toString(), '90');
    expect(await repo.syncCursor(), 'cursor-10');
    expect((await repo.syncCounts()).pending, 0);
  });

  test(
    'feed page and checkpoint roll back together on invalid server projection',
    () async {
      await repo.applyFeed([], 'before');
      expect(
        () => repo.applyFeed([
          {
            'projection': {'id': 'bad', 'revision': '1', 'title': 'broken'},
          },
        ], 'after'),
        throwsA(anything),
      );
      expect(await repo.syncCursor(), 'before');
      expect((await repo.page()).total, 0);
    },
  );

  test('rejected initial creation stays visible and a new manual edit can repair it', () async {
    final entry = await repo.save(draft('Synthetic', '80'));
    final op = (await repo.pendingOperations()).single;
    await repo.acknowledge([
      {
        'operation_id': op['operation_id'],
        'status': 'REJECTED',
        'code': 'INVALID_MODIFICATION_TIME',
      },
    ]);
    expect((await repo.page()).total, 1);
    expect((await repo.syncCounts()).rejected, 1);
    await repo.save(
      draft('Synthetic', '20'),
      original: (await repo.page()).entries.single,
    );
    final repaired = (await repo.pendingOperations()).single;
    expect(repaired['action'], 'CREATE_ENTRY');
    expect((repaired['payload'] as Map)['title'], 'Synthetic');
    await repo.acknowledge([
      {
        'operation_id': repaired['operation_id'],
        'status': 'APPLIED',
        'projection': projection(entry.id, '20', '1'),
      },
    ]);
    expect((await repo.syncCounts()).rejected, 0);
  });

  test('account binding cannot be reassigned and guest copying preserves data and sequences', () async {
    final entry = await repo.save(draft('Synthetic', '30'));
    await repo.save(draft('Synthetic', '20'), original: entry);
    final account = await LibraryRepository.open(
      '${directory.path}/account.sqlite',
      deviceId: await repo.installationId(),
    );
    await account.bindAccount('alice', 'https://server.invalid');
    await account.copyGuest(repo.path);
    expect((await repo.page()).total, 1);
    expect((await account.page()).entries.single.progress.toString(), '20');
    expect(
      (await account.pendingOperations()).map((r) => r['device_seq']).toList(),
      ['1', '2'],
    );
    expect(
      () => account.bindAccount('bob', 'https://server.invalid'),
      throwsStateError,
    );
    expect(() => account.copyGuest(repo.path), throwsStateError);
    final bob = await LibraryRepository.open('${directory.path}/bob.sqlite');
    expect((await bob.page()).total, 0);
  });

  test(
    'snapshot progress is durable and pending local commands survive bootstrap',
    () async {
      final local = await repo.save(draft('Local', '12'));
      await repo.startSnapshot('snapshot', 'at-revision-5');
      await repo.applySnapshot([
        projection('remote', '30', '5'),
      ], nextAfter: 'remote');
      final reopened = await LibraryRepository.open(repo.path);
      expect((await reopened.snapshotProgress())['next_after'], 'remote');
      expect(await reopened.syncCursor(), isNull);
      await reopened.applySnapshot([], complete: true);
      expect(await reopened.syncCursor(), 'at-revision-5');
      expect((await reopened.page()).total, 2);
      expect(
        (await reopened.pendingOperations()).single['entity_id'],
        local.id,
      );
    },
  );

  test('pending deletion is preserved across pulls and rejected deletion restores server value', () async {
    final entry = await repo.save(draft('Synthetic', '80'));
    final create = (await repo.pendingOperations()).single;
    await repo.acknowledge([
      {
        'operation_id': create['operation_id'],
        'status': 'APPLIED',
        'projection': projection(entry.id, '80', '1'),
      },
    ]);
    await repo.delete((await repo.page()).entries.single);
    await repo.applyFeed([
      {'projection': projection(entry.id, '80', '2')},
    ], 'r2');
    expect((await repo.page()).total, 0);
    final deletion = (await repo.pendingOperations()).single;
    await repo.acknowledge([
      {
        'operation_id': deletion['operation_id'],
        'status': 'REJECTED',
        'code': 'INVALID_MODIFICATION_TIME',
      },
    ]);
    expect((await repo.page()).entries.single.progress.toString(), '80');
  });

  test('migration from v1 preserves old outbox and content exactly', () async {
    await repo.save(draft('Synthetic', '30'));
    final db = sqlite3.open(repo.path);
    final before = db
        .select(
          'SELECT payload_json,payload_hash,result_json,created_at FROM outbox_operation',
        )
        .single
        .values
        .toList();
    // Restore the actual version-1 columns while keeping their constraints.
    db.execute('DROP TABLE entry_details');
    db.execute('DROP TABLE tracker_account');
    db.execute('DROP TABLE tracker_state');
    db.execute('DROP INDEX entry_owner_recent');
    db.execute('DROP INDEX outbox_entity');
    db.execute('DROP INDEX outbox_pending');
    for (final column in [
      'acknowledged',
      'sync_error',
      'wire_json',
      'changed_json',
      'error_resolved',
    ]) {
      db.execute('ALTER TABLE outbox_operation DROP COLUMN $column');
    }
    db.execute('ALTER TABLE local_library_entry DROP COLUMN deleted');
    for (final name in [
      'restored_import_provenance',
      'import_row',
      'import_job',
      'local_source_binding',
      'sync_base',
      'sync_state',
      'account_binding',
      'snapshot_seen',
    ]) {
      db.execute('DROP TABLE $name');
    }
    db.userVersion = 1;
    db.close();
    final migrated = await LibraryRepository.open(repo.path);
    expect((await migrated.page()).entries.single.progress.toString(), '30');
    final check = sqlite3.open(repo.path);
    expect(
      check
          .select(
            'SELECT payload_json,payload_hash,result_json,created_at FROM outbox_operation',
          )
          .single
          .values
          .toList(),
      before,
    );
    check.close();
    expect((await migrated.pendingOperations()).length, 1);
  });
}
