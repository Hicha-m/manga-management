import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manga_management/library/library_page.dart';
import 'package:manga_management/library/library_repository.dart';

void main() {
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
