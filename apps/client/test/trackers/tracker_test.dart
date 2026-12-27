import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:manga_management/catalog/catalog_client.dart';
import 'package:manga_management/library/cover_cache.dart';
import 'package:manga_management/library/entry_details.dart';
import 'package:manga_management/library/entry_dialog.dart';
import 'package:manga_management/library/library_entry.dart';
import 'package:manga_management/library/library_page.dart';
import 'package:manga_management/library/library_repository.dart';
import 'package:manga_management/trackers/anilist_client.dart';
import 'package:manga_management/trackers/tracker_controller.dart';

RemoteReading reading(
  int progress, {
  int id = 10,
  int? mal = 20,
  ReadingStatus status = ReadingStatus.reading,
  DateTime? at,
  EntryDetails details = const EntryDetails(),
}) => RemoteReading(
  details: details,
  mediaId: id,
  malId: mal,
  title: 'Titre $id',
  type: WorkType.manhwa,
  status: status,
  progress: progress,
  updatedAt: at,
);

EntryDraft draft(String chapter, {ReadingStatus? status}) => EntryDraft(
  title: 'Ma fiche',
  type: WorkType.manhwa,
  status: status ?? ReadingStatus.reading,
  progress: Chapter.parse(chapter),
);

http.Response json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

Map<String, Object?> media(
  int id, {
  String country = 'KR',
  String format = 'MANGA',
}) => {
  'status': 'CURRENT',
  'progress': id,
  'updatedAt': 1700000000,
  'media': {
    'id': id,
    'idMal': null,
    'format': format,
    'countryOfOrigin': country,
    'title': {'english': null, 'romaji': 'Œuvre $id', 'native': '작품'},
  },
};

void main() {
  final past = DateTime.utc(2020);
  final future = DateTime.now().toUtc().add(const Duration(minutes: 5));
  late Directory directory;
  late LibraryRepository repo;

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('manga-tracker-');
    repo = await LibraryRepository.open('${directory.path}/db.sqlite');
    await repo.connectTracker('lecteur');
  });
  tearDown(() => directory.deleteSync(recursive: true));

  Future<TrackerReport> apply(RemoteReading value) =>
      repo.applyTracker('lecteur', [value]);
  Future<LibraryEntry> only() async => (await repo.page()).entries.single;

  group('fusion', () {
    test('une nouvelle lecture est créée puis avance, sans écho', () async {
      expect((await apply(reading(3, at: past))).created, 1);
      expect((await apply(reading(3, at: past))).changed, isFalse);
      final report = await apply(reading(4, at: future));
      expect(report.updated, 1);
      final entry = await only();
      expect(entry.title, 'Titre 10');
      expect(entry.type, WorkType.manhwa);
      expect('${entry.progress}', '4');
      expect((await repo.syncCounts()).pending, 2);
    });

    test('première rencontre : la plus grande progression gagne', () async {
      const refs = {'mal_manga': '20', 'anilist_manga': '10'};
      await repo.createFromCatalog(draft('50'), refs);
      await apply(reading(30, at: future));
      expect('${(await only()).progress}', '50');

      await repo.createFromCatalog(draft('5'), {'anilist_manga': '11'});
      await apply(
        reading(9, id: 11, mal: null, status: ReadingStatus.completed),
      );
      final behind = (await repo.page()).entries.first;
      expect('${behind.progress}', '9');
      expect(behind.status, ReadingStatus.completed);
    });

    test('une correction locale à la baisse survit à AniList', () async {
      await apply(reading(80, at: past));
      await repo.save(draft('20'), original: await only());
      await apply(reading(80, at: past));
      expect('${(await only()).progress}', '20');
      // Changement distant antérieur à la correction : ignoré.
      await apply(reading(81, at: past));
      expect('${(await only()).progress}', '20');
      await apply(reading(82, at: future));
      expect('${(await only()).progress}', '82');
    });

    test('modifier le titre ne bloque pas la progression distante', () async {
      await apply(reading(5, at: past));
      final entry = await only();
      await repo.save(
        EntryDraft(
          title: 'Titre corrigé',
          type: entry.type,
          status: entry.status,
          progress: entry.progress,
        ),
        original: entry,
      );
      await apply(reading(6, at: past.add(const Duration(days: 1))));
      final after = await only();
      expect(after.title, 'Titre corrigé');
      expect('${after.progress}', '6');
    });

    test('une correction à la baisse faite sur AniList est reprise', () async {
      await apply(reading(80, at: past));
      await apply(reading(20, at: future));
      expect('${(await only()).progress}', '20');
    });

    test('une fiche supprimée ne revient pas', () async {
      await apply(reading(3, at: past));
      await repo.delete(await only());
      await apply(reading(4, at: future));
      expect((await repo.page()).total, 0);
    });

    test('deux fiches pour une œuvre : signalées, non modifiées', () async {
      await repo.createFromCatalog(draft('1'), {'mal_manga': '20'});
      await repo.createFromCatalog(draft('2'), {'anilist_manga': '10'});
      final report = await apply(reading(9, at: future));
      expect(report.review, 1);
      expect(report.changed, isFalse);
      expect((await repo.page()).total, 2);
    });

    test('deux appareils créent la même identité', () async {
      final other = await LibraryRepository.open('${directory.path}/b.sqlite');
      await other.connectTracker('lecteur');
      await apply(reading(3, at: past));
      await other.applyTracker('lecteur', [reading(3, at: past)]);
      expect((await other.page()).entries.single.id, (await only()).id);
    });

    test('réponse arrivée après la déconnexion : rien n’est écrit', () async {
      await repo.disconnectTracker();
      expect((await apply(reading(3))).changed, isFalse);
      expect((await repo.page()).total, 0);
    });

    test('se reconnecter avec le même pseudo garde les corrections', () async {
      await apply(reading(80, at: past));
      await repo.save(draft('20'), original: await only());
      await repo.disconnectTracker();
      await repo.connectTracker('Lecteur');
      await repo.applyTracker('Lecteur', [reading(80, at: past)]);
      expect('${(await only()).progress}', '20');
    });
  });

  test('un ajout du catalogue après suppression reste suivi', () async {
    const refs = {'mal_manga': '20', 'anilist_manga': '10'};
    final first = await repo.createFromCatalog(draft('1'), refs);
    await expectLater(
      repo.createFromCatalog(draft('1'), refs),
      throwsStateError,
    );
    await repo.delete(first);
    final second = await repo.createFromCatalog(draft('2'), refs);
    expect(second.id, isNot(first.id));
    await apply(reading(7, at: future));
    expect('${(await only()).progress}', '7');
  });

  group('informations des œuvres', () {
    const details = EntryDetails(
      cover: 'https://images.test/a.jpg',
      otherTitles: ['Na Honjaman Level Up'],
      chapters: 200,
      genres: ['Action'],
      description: 'Un résumé.',
      siteUrl: 'https://anilist.co/manga/10',
    );

    test('arrivent sans nouveau chapitre et servent à la recherche', () async {
      await apply(reading(50, at: past));
      final report = await apply(reading(50, at: past, details: details));
      expect(report.changed, isFalse);
      expect(report.visible, isTrue);
      expect(
        (await apply(reading(50, at: past, details: details))).visible,
        isFalse,
      );
      final found = await repo.page(query: 'honjaman');
      expect(found.total, 1);
      expect(found.entries.single.details!.cover, details.cover);
      expect(found.entries.single.progressLabel, 'Chapitre 50 / 200');
      expect(found.entries.single.completion, .25);
      // Rien de public ne part dans les opérations personnelles.
      expect((await repo.syncCounts()).pending, 1);
    });

    test('un total dépassé n’est pas affiché', () async {
      await apply(reading(201, at: past, details: details));
      expect((await only()).progressLabel, 'Chapitre 201');
      expect((await only()).completion, isNull);
    });

    test('le résumé perd ses balises', () {
      expect(
        EntryDetails.plainText('A &amp; <i>B</i><br><br>\nC'),
        'A & B\n\nC',
      );
      expect(EntryDetails.plainText('<br>'), isNull);
    });

    test('une couverture n’est téléchargée qu’une fois', () async {
      var calls = 0, fail = true;
      CoverCache cache() => CoverCache(
        '${directory.path}/covers',
        transport: MockClient((_) async {
          calls++;
          return fail
              ? http.Response('', 500)
              : http.Response.bytes([1, 2], 200);
        }),
      );
      final first = cache();
      expect(await first.get(details.cover!), isNull);
      fail = false;
      expect((await first.get(details.cover!))!.readAsBytesSync(), [1, 2]);
      expect(await cache().get(details.cover!), isNotNull);
      expect(calls, 2);
      expect(await first.get('http://images.test/a.jpg'), isNull);
    });

    for (final size in const [Size(390, 844), Size(1280, 720)]) {
      testWidgets('la fiche tient dans ${size.width.toInt()} px', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final entry = LibraryEntry(
          id: 'a',
          position: 1,
          title: 'Solo & Cie',
          type: WorkType.manhwa,
          status: ReadingStatus.reading,
          progress: Chapter.parse('50'),
          localRevision: 1,
          details: details,
        );
        final opened = <Uri>[];
        final steps = <int>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: EntryDialog(
                entry: entry,
                covers: null,
                canShowHistory: false,
                onStep: (entry, delta) async {
                  steps.add(delta);
                  return null;
                },
                openUrl: (url) async {
                  opened.add(url);
                  return true;
                },
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Chapitre 50 / 200'), findsOneWidget);
        await tester.tap(find.text('Lire sur comix.li'));
        expect(opened.single.host, 'comix.li');
        expect(opened.single.queryParameters['q'], 'Solo & Cie');
        await tester.tap(find.byTooltip('Ajouter un chapitre'));
        await tester.pump();
        expect(steps, [1]);
        expect(find.textContaining('non enregistrée'), findsOneWidget);
      });
    }
  });

  test('page récente : ordre, filtre et pagination', () async {
    final a = await repo.save(draft('1'));
    await repo.save(draft('2', status: ReadingStatus.paused));
    await repo.save(draft('3'));
    await repo.save(draft('10'), original: a);
    Future<List<String>> chapters({int? before, ReadingStatus? status}) async =>
        (await repo.page(
          before: before,
          status: status,
          recentFirst: true,
          limit: 2,
        )).entries.map((e) => '${e.progress}').toList();
    expect(await chapters(), ['10', '3']);
    final last = (await repo.page(recentFirst: true, limit: 2)).entries.last;
    expect(await chapters(before: last.position), ['2']);
    expect(await chapters(status: ReadingStatus.paused), ['2']);
    expect((await repo.page(status: ReadingStatus.reading)).total, 2);
  });

  group('AniList', () {
    test('lit tous les morceaux, dédoublonne et déduit le type', () async {
      final chunks = <Object?>[];
      final client = AniListClient(
        transport: MockClient((request) async {
          final variables = (jsonDecode(request.body) as Map)['variables'];
          chunks.add(variables['chunk']);
          expect(variables['name'], 'lecteur');
          final first = variables['chunk'] == 1;
          return json({
            'data': {
              'MediaListCollection': {
                'hasNextChunk': first,
                'lists': [
                  {
                    'entries': first
                        ? [media(1), media(2, country: 'JP')]
                        : [media(1), media(3, format: 'NOVEL')],
                  },
                ],
              },
            },
          });
        }),
      );
      final list = await client.mangaList('lecteur');
      expect(chunks, [1, 2]);
      expect(list.map((r) => r.mediaId), [1, 2, 3]);
      expect(list.map((r) => r.type), [
        WorkType.manhwa,
        WorkType.manga,
        WorkType.other,
      ]);
      expect(list.first.title, 'Œuvre 1');
      expect(list.first.updatedAt!.isUtc, isTrue);
    });

    test('erreurs lisibles', () async {
      Future<Object?> failure(http.Response response) async {
        try {
          await AniListClient(transport: MockClient((_) async => response))
              .mangaList('x');
        } on TrackerError catch (error) {
          return error;
        }
        return null;
      }

      Object errors(String message) => {
        'errors': [
          {'message': message},
        ],
      };
      expect(
        '${await failure(json(errors('User not found'), 404))}',
        contains('introuvable'),
      );
      expect(
        '${await failure(json(errors('Private User'), 404))}',
        contains('privé'),
      );
      expect(
        '${await failure(http.Response('<html>', 502))}',
        contains('indisponible'),
      );
      final limited = await failure(
        http.Response('{}', 429, headers: {'retry-after': '30'}),
      );
      expect((limited! as TrackerError).retryAfter!.inSeconds, 30);
    });
  });

  test(
    'le contrôleur espace ses appels et garde les données en cas de panne',
    () async {
      var calls = 0, clock = DateTime.utc(2026), fail = false;
      final controller = TrackerController(
        repo,
        AniListClient(
          transport: MockClient((_) async {
            calls++;
            if (fail) return http.Response('', 500);
            return json({
              'data': {
                'MediaListCollection': {
                  'hasNextChunk': false,
                  'lists': [
                    {
                      'entries': [media(1)],
                    },
                  ],
                },
              },
            });
          }),
        ),
        now: () => clock,
      );
      expect(await controller.refresh(), isTrue);
      expect(await controller.refresh(), isFalse);
      expect(calls, 1);
      clock = clock.add(const Duration(minutes: 3));
      fail = true;
      expect(await controller.refresh(), isFalse);
      expect(calls, 2);
      expect(controller.message, contains('conservées'));
      expect((await repo.page()).total, 1);
      controller.dispose();
    },
  );

  final catalog = CatalogClient(
    transport: MockClient((request) async {
      expect(request.url.queryParameters['q'], 'épée');
      return json({
        'data': [
          {'id': 1, 'state': 'merged', 'title': 'Ancienne fiche'},
          {
            'id': 2,
            'state': 'active',
            'title': 'Épée',
            'romanized_title': 'Geom',
            'type': 'manhwa',
            'year': 2021,
            'source': {
              'anilist': {'id': 10},
              'my_anime_list': {'id': 20},
              'manga_updates': {'id': null},
            },
          },
        ],
      });
    }),
  );

  test(
    'le catalogue écarte les fiches fusionnées et garde les identifiants',
    () async {
      final work = (await catalog.search(' épée ')).single;
      expect(work.type, WorkType.manhwa);
      expect(work.references, {'mal_manga': '20', 'anilist_manga': '10'});
    },
  );

  testWidgets('sur téléphone, ajouter depuis le catalogue relie la fiche', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    await tester.pumpWidget(
      MaterialApp(
        home: LibraryPage(
          repository: repo,
          catalog: catalog,
          onTracker: () {},
          trackerMessage: 'AniList à jour',
        ),
      ),
    );
    await settle();
    await tester.tap(find.text('Ajouter une œuvre'));
    await settle();
    await tester.enterText(find.byType(TextFormField).first, 'épée');
    await tester.tap(find.text('Chercher dans le catalogue'));
    await settle();
    await tester.tap(find.text('Épée'));
    await settle();
    expect(find.text('Œuvre reliée au catalogue.'), findsOneWidget);
    expect(find.text('Manhwa'), findsOneWidget);
    await tester.tap(find.text('Enregistrer'));
    await settle();
    expect(find.textContaining('Manhwa · À lire'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final known = await tester.runAsync(
      () => repo.entryForReferences({'anilist_manga': '10'}),
    );
    expect(known?.title, 'Épée');
    await tester.pumpWidget(const SizedBox());
  });
}
