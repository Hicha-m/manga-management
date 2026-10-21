// Explicitly run by MANGA_TEST_FLUTTER=1 backend/tests/run-integration.sh.
// No real credentials or platform keychain: real HTTP, Kestrel, PostgreSQL and SQLite.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:manga_management/library/library_entry.dart';
import 'package:manga_management/imports/import_parser.dart';
import 'package:manga_management/library/library_repository.dart';
import 'package:manga_management/sync/api_connection.dart';
import 'package:manga_management/sync/sync_controller.dart';
import 'package:uuid/uuid.dart';

class _Vault implements SessionVault {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async {
    this.value = value;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

class _DropOnce extends http.BaseClient {
  final _inner = http.Client();
  bool dropNextPush = false;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);
    if (dropNextPush &&
        request.url.path.endsWith('/sync/push') &&
        response.statusCode == 200) {
      dropNextPush = false;
      await response.stream.drain<void>();
      throw http.ClientException('Synthetic response lost after commit');
    }
    return response;
  }

  @override
  void close() => _inner.close();
}

EntryDraft _draft(String value) => EntryDraft(
  title: 'Synthetic live manga',
  type: WorkType.manga,
  status: ReadingStatus.reading,
  progress: Chapter.parse(value),
);

void main() {
  test('two local devices converge after offline edits and a lost push response, without cross-account data', () async {
    final url = Platform.environment['MANGA_SYNC_URL'];
    if (url == null) {
      throw StateError(
        'Run through backend/tests/run-integration.sh with MANGA_TEST_FLUTTER=1.',
      );
    }
    final directory = await Directory.systemTemp.createTemp('manga-live-');
    final vaultA = _Vault();
    final vaultB = _Vault();
    final transport = _DropOnce();
    final deviceA = const Uuid().v4();
    final deviceB = const Uuid().v4();
    final email = 'live-${const Uuid().v4()}@example.invalid';
    final apiA = ApiConnection(url, vault: vaultA, allowLocalHttp: true);
    final apiB = ApiConnection(
      url,
      vault: vaultB,
      transport: transport,
      allowLocalHttp: true,
    );
    final repoA = await LibraryRepository.open(
      '${directory.path}/a.sqlite',
      deviceId: deviceA,
    );
    final repoB = await LibraryRepository.open(
      '${directory.path}/b.sqlite',
      deviceId: deviceB,
    );
    final a = SyncController(repoA, apiA);
    var b = SyncController(repoB, apiB);
    ApiConnection? resumed;
    SyncController? resumedSync;
    try {
      await apiA.login(
        email: email,
        password: 'Synthetic live password 2026!',
        deviceId: deviceA,
        platform: 'WINDOWS',
        register: true,
      );
      await apiB.login(
        email: email,
        password: 'Synthetic live password 2026!',
        deviceId: deviceB,
        platform: 'ANDROID',
      );
      await repoA.save(_draft('80'));
      await a.synchronize();
      expect(a.rejected, 0);
      expect(a.pending, 0);
      await b.synchronize();
      expect((await repoB.page()).entries.single.progress.toString(), '80');
      // Phone edits first while offline; PC corrects later. Arrival order is reversed.
      await repoB.save(
        _draft('90'),
        original: (await repoB.page()).entries.single,
      );
      await repoA.save(
        _draft('20'),
        original: (await repoA.page()).entries.single,
      );
      await a.synchronize();
      await b.synchronize();
      expect((await repoB.page()).entries.single.progress.toString(), '20');
      await a.synchronize();
      expect((await repoA.page()).entries.single.progress.toString(), '20');
      // Lose the response after PostgreSQL committed. Same UUID/sequence is retried.
      await repoB.save(
        _draft('21'),
        original: (await repoB.page()).entries.single,
      );
      final frozen = await repoB.pendingOperations();
      transport.dropNextPush = true;
      await b.synchronize();
      expect((await repoB.syncCounts()).pending, 1);
      expect(await repoB.pendingOperations(), frozen);
      b.dispose();
      b = SyncController(
        repoB,
        apiB,
      ); // Process restart also clears only backoff.
      await b.synchronize();
      expect((await repoB.syncCounts()).pending, 0);
      await a.synchronize();
      expect((await repoA.page()).entries.single.progress.toString(), '21');
      // Imported entries use the same durable outbox and convergence rules.
      final source = ImportParser.parseSync(
        utf8.encode('title;chapter;mal\nSynthetic import;80;424242'),
      );
      final importA = await repoA.stageImport(
        source.hash,
        source.format,
        source.rows.map((r) => r.toJson()).toList(),
      );
      await repoA.confirmImport(importA);
      await repoA.applyImportBatch(importA);
      await a.synchronize();
      await b.synchronize();
      final later = ImportParser.parseSync(
        utf8.encode('title;chapter;mal\nSynthetic import;20;424242'),
      );
      final importB = await repoB.stageImport(
        later.hash,
        later.format,
        later.rows.map((r) => r.toJson()).toList(),
      );
      expect((await repoB.importPage(importB)).single['state'], 'EXISTING');
      await repoB.selectImportRow(importB, 1, true);
      await repoB.confirmImport(importB);
      await repoB.applyImportBatch(importB);
      await b.synchronize();
      await a.synchronize();
      expect(
        (await repoA.page(query: 'Synthetic import')).entries.single.progress
            .toString(),
        '20',
      );

      final entry = (await repoA.page(query: 'Synthetic live manga'))
          .entries
          .single;
      final history = await apiA.request('library/entries/${entry.id}/history');
      expect(
        (history['items'] as List).length,
        4,
      ); // create, older phone, PC correction, chapter21; no retry duplicate.

      // A backup restoration is a new explicit edit, synchronized like a manual correction.
      final backup = await repoA.exportPrivateBackup();
      final imported = (await repoA.page(query: 'Synthetic import'))
          .entries
          .single;
      await repoA.save(
        imported.draft(progress: Chapter.parse('12')),
        original: imported,
      );
      await a.synchronize();
      await b.synchronize();
      final decoded = await ImportParser.parse(utf8.encode(backup));
      final restoration = await repoB.stageImport(
        decoded.hash,
        decoded.format,
        decoded.rows.map((r) => r.toJson()).toList(),
        backupBytes: decoded.backupBytes,
      );
      final chosen = (await repoB.importPage(restoration)).singleWhere(
        (row) =>
            (jsonDecode(row['raw_json'] as String) as Map)['title'] ==
            'Synthetic import',
      );
      await repoB.selectImportRow(
        restoration,
        chosen['row_number'] as int,
        true,
      );
      await repoB.confirmImport(restoration);
      await repoB.applyImportBatch(restoration);
      await b.synchronize();
      await a.synchronize();
      expect(
        (await repoA.page(query: 'Synthetic import')).entries.single.progress
            .toString(),
        '20',
      );
      expect((await repoB.syncCounts()).rejected, 0);
      resumed = ApiConnection(
        url,
        vault: vaultA,
        session: AccountSession.fromJson(
          Map<String, Object?>.from(jsonDecode(vaultA.value!) as Map),
        ),
        allowLocalHttp: true,
      );
      resumedSync = SyncController(
        await LibraryRepository.open(repoA.path),
        resumed,
      );
      await resumedSync.synchronize();
      expect(resumedSync.rejected, 0);
      final otherVault = _Vault();
      final other = ApiConnection(url, vault: otherVault, allowLocalHttp: true);
      final otherRepo = await LibraryRepository.open(
        '${directory.path}/other.sqlite',
        deviceId: const Uuid().v4(),
      );
      await other.login(
        email: 'other-${const Uuid().v4()}@example.invalid',
        password: 'Synthetic live password 2026!',
        deviceId: await otherRepo.installationId(),
        platform: 'WINDOWS',
        register: true,
      );
      final otherSync = SyncController(otherRepo, other);
      await otherSync.synchronize();
      expect((await otherRepo.page()).total, 0);
      await expectLater(
        otherRepo.bindAccount(apiA.session!.userId, apiA.session!.baseUrl),
        throwsStateError,
      );
      otherSync.dispose();
      await other.logout();
      expect(otherVault.value, isNull);
      other.close();
    } finally {
      a.dispose();
      b.dispose();
      resumedSync?.dispose();
      resumed?.close();
      apiA.close();
      apiB.close();
      await directory.delete(recursive: true);
    }
  });
}
