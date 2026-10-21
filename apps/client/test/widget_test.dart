import 'dart:io';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manga_management/library/library_page.dart';
import 'package:manga_management/imports/import_dialog.dart';
import 'package:manga_management/imports/import_parser.dart';
import 'package:manga_management/library/library_entry.dart';
import 'package:manga_management/library/library_repository.dart';

void main() {
  testWidgets('import dialog fits a phone screen and exposes local export', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    late Directory dir;
    late LibraryRepository repo;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('import-ui-');
      repo = await LibraryRepository.open('${dir.path}/db.sqlite');
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ImportDialog(repository: repo, onChanged: () {}),
        ),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(find.text('Exporter en CSV'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    dir.deleteSync(recursive: true);
  });
  testWidgets('saved backup preview keeps restore context on a phone screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    late Directory dir;
    late LibraryRepository repo;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('backup-preview-');
      final source = await LibraryRepository.open('${dir.path}/source.sqlite');
      repo = await LibraryRepository.open('${dir.path}/target.sqlite');
      await source.save(
        EntryDraft(
          title: 'Lecture sauvegardée',
          type: WorkType.manga,
          status: ReadingStatus.paused,
          progress: null,
        ),
      );
      final document = await ImportParser.parse(
        utf8.encode(await source.exportPrivateBackup()),
      );
      final job = await repo.stageImport(
        document.hash,
        document.format,
        document.rows.map((r) => r.toJson()).toList(),
        backupBytes: document.backupBytes,
      );
      expect((await repo.importBackupManifest(job))?['schema_version'], 1);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ImportDialog(repository: repo, onChanged: () {}),
        ),
      ),
    );
    for (
      var i = 0;
      i < 50 && find.text('Sauvegarde privée v1').evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      if (find.text('Sauvegarde privée v1').evaluate().isEmpty) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -150));
        await tester.pump();
      }
    }
    await tester.ensureVisible(find.text('Sauvegarde privée v1'));
    await tester.tap(find.text('Sauvegarde privée v1'));
    for (
      var i = 0;
      i < 50 && find.textContaining('Sauvegarde du').evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
    expect(
      find.textContaining('Cocher rétablit la fiche complète'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    dir.deleteSync(recursive: true);
  });

  testWidgets('editor rejects blank titles and invalid chapters', (
    tester,
  ) async {
    late Directory directory;
    late LibraryRepository repo;
    await tester.runAsync(() async {
      directory = await Directory.systemTemp.createTemp('manga-editor-test-');
      repo = await LibraryRepository.open('${directory.path}/library.sqlite');
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: EntryEditor(repository: repo)),
      ),
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pump();
    expect(find.text('Indiquez un titre.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Lecture test');
    await tester.enterText(find.byType(TextFormField).last, '-1');
    await tester.tap(find.text('Enregistrer'));
    await tester.pump();
    expect(
      find.text('Chapitre positif, avec 3 décimales maximum.'),
      findsOneWidget,
    );
    await tester.runAsync(() async {
      expect((await repo.page()).total, 0);
    });
    await tester.pumpWidget(const SizedBox());
    directory.deleteSync(recursive: true);
  });
}
