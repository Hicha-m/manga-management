import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manga_management/library/library_page.dart';
import 'package:manga_management/imports/import_dialog.dart';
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
