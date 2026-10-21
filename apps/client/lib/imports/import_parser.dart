import 'dart:convert';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:csv/csv.dart';
import 'package:xml/xml.dart';

import '../library/library_entry.dart';
import '../backup/backup_format.dart';

class ImportOptions {
  const ImportOptions({
    this.type = WorkType.other,
    this.status = ReadingStatus.planned,
    this.statusMapping = const {},
    this.titleColumn,
    this.progressColumn,
    this.hasHeader,
  });
  final WorkType type;
  final ReadingStatus status;
  final Map<String, ReadingStatus> statusMapping;
  final String? titleColumn, progressColumn;
  final bool? hasHeader;
}

class ImportRow {
  const ImportRow({
    required this.number,
    required this.title,
    required this.progress,
    required this.status,
    required this.type,
    required this.references,
    this.problem,
    this.sourceStatus,
    this.extras = const {},
  });
  final int number;
  final String title;
  final String? progress;
  final ReadingStatus? status;
  final WorkType type;
  final Map<String, String> references;
  final String? problem, sourceStatus;
  final Map<String, Object?> extras;
  Map<String, Object?> toJson() => {
    'number': number,
    'title': title,
    'progress': progress,
    'status': status?.code,
    'type': type.code,
    'references': references,
    'problem': problem,
    'source_status': sourceStatus,
    'extras': extras,
  };
}

class ImportDocument {
  const ImportDocument(
    this.format,
    this.hash,
    this.rows, {
    this.columns = const [],
    this.backupBytes,
    this.backupManifest,
  });
  final String format, hash;
  final List<ImportRow> rows;
  final List<String> columns;
  final List<int>? backupBytes;
  final Map<String, Object?>? backupManifest;
}

class ImportParser {
  static const maxBytes = 20 * 1024 * 1024;
  static const maxRows = 20000;
  static Future<ImportDocument> parse(
    List<int> bytes, {
    ImportOptions options = const ImportOptions(),
  }) => Isolate.run(() => parseSync(bytes, options: options));
  static ImportDocument parseSync(
    List<int> bytes, {
    ImportOptions options = const ImportOptions(),
  }) {
    if (bytes.length > maxBytes) {
      throw const FormatException('Fichier limité à 20 Mio.');
    }
    final text = utf8.decode(bytes).replaceFirst(RegExp(r'^\uFEFF'), '').trim();
    if (text.isEmpty) throw const FormatException('Le fichier est vide.');
    final hash = sha256.convert(bytes).toString();
    if (text.startsWith('<')) {
      if (RegExp(
        r'<!\s*(DOCTYPE|ENTITY)',
        caseSensitive: false,
      ).hasMatch(text)) {
        throw const FormatException(
          'Les déclarations DTD et entités externes ne sont pas acceptées.',
        );
      }
      final document = XmlDocument.parse(text);
      if (document.rootElement.name.local != 'myanimelist') {
        throw const FormatException('Format XML non reconnu.');
      }
      if (document.rootElement.findElements('anime').isNotEmpty) {
        throw const FormatException(
          'Les animes sont prévus après le MVP ; aucun épisode n’est importé comme chapitre.',
        );
      }
      final items = document.rootElement.findElements('manga').toList();
      if (items.length > maxRows) {
        throw const FormatException('Trop de lignes.');
      }
      final rows = <ImportRow>[];
      for (var i = 0; i < items.length; i++) {
        final item = items[i];
        String value(String key) => item.getElement(key)?.innerText ?? '';
        rows.add(
          _row(
            i + 1,
            value('manga_title'),
            value('my_read_chapters'),
            value('my_status'),
            options,
            refs: {'mal_manga': value('manga_mangadb_id')},
            extras: {
              'volumes': value('my_read_volumes'),
              'score': value('my_score'),
              'comments': value('my_comments'),
              'tags': value('my_tags'),
            },
          ),
        );
      }
      return ImportDocument('MAL manga XML', hash, rows);
    }
    if (text.startsWith('[') || text.startsWith('{')) {
      final data = jsonDecode(text);
      if (data is Map && data['format'] == BackupFormat.name) {
        final backup = BackupFormat.decode(bytes);
        final byId = <String, List<Map<String, Object?>>>{};
        for (final source in backup.sources) {
          (byId[source['entity_id'] as String] ??= []).add(source);
        }
        return ImportDocument(
          'Sauvegarde privée v1',
          hash,
          [
            for (var i = 0; i < backup.entries.length; i++)
              _row(
                i + 1,
                backup.entries[i]['title'] as String,
                backup.entries[i]['progress'] as String? ?? '',
                backup.entries[i]['status'] as String,
                const ImportOptions(),
                workType: backup.entries[i]['type'] as String,
                refs: {'entry': backup.entries[i]['id'] as String},
                extras: {
                  'backup_sources': byId[backup.entries[i]['id']] ?? [],
                  'original_modified_at': backup.entries[i]['modified_at'],
                  'backup_hash': backup.hash,
                },
              ),
          ],
          backupBytes: bytes,
          backupManifest: backup.manifest,
        );
      }

      final rows = <ImportRow>[];
      if (data is List) {
        if (data.length > maxRows) {
          throw const FormatException('Trop de lignes.');
        }
        for (var i = 0; i < data.length; i++) {
          final item = data[i];
          if (item is! Map || item['md_comics'] is! Map) {
            throw const FormatException('Tableau JSON Comick attendu.');
          }
          final comic = item['md_comics'] as Map;
          final chapter = item['md_chapters'] as Map?;
          rows.add(
            _row(
              i + 1,
              '${comic['title'] ?? ''}',
              '${chapter?['chap'] ?? ''}',
              '${item['type'] ?? ''}',
              options,
              refs: {'comick_internal': '${comic['id'] ?? ''}'},
              extras: {
                'volumes': chapter?['vol'],
                'score': item['score'],
                'read_at': item['read_at'],
              },
            ),
          );
        }
        return ImportDocument('Comick JSON', hash, rows);
      }
      if (data is Map && data['lists'] is List) {
        final items = data['lists'] as List;
        if (items.length > maxRows) {
          throw const FormatException('Trop de lignes.');
        }
        for (var i = 0; i < items.length; i++) {
          final item = items[i] as Map;
          rows.add(
            _row(
              i + 1,
              '',
              '${item['progress'] ?? ''}',
              '${item['status'] ?? ''}',
              options,
              refs: {'anilist_unresolved': '${item['series_id'] ?? ''}'},
              extras: {
                'series_type': item['series_type'],
                'updated_at': item['updated_at'],
                'progress_volume': item['progress_volume'],
              },
              problem: 'Titre et type de média à résoudre depuis l’identifiant AniList.',
            ),
          );
        }
        // Account/profile/activity fields from GDPR are deliberately not retained.
        return ImportDocument(
          'AniList GDPR (identités à résoudre)',
          hash,
          rows,
        );
      }
      throw const FormatException('Format JSON non reconnu.');
    }
    // Strictly reject unclosed quotes before the tolerant CSV codec decodes.
    var quoted = false;
    for (var i = 0; i < text.length; i++) {
      if (text[i] == '"') {
        if (quoted && i + 1 < text.length && text[i + 1] == '"') {
          i++;
        } else {
          quoted = !quoted;
        }
      }
    }
    if (quoted) {
      throw const FormatException('Champ CSV entre guillemets non terminé.');
    }
    final table = Csv(dynamicTyping: false).decode(text);
    if (table.isEmpty) throw const FormatException('Aucune ligne CSV.');
    final first = table.first
        .map((v) => v.toString().trim().toLowerCase())
        .toList();
    const titleAliases = ['title', 'titre', 'name', 'manga', 'nom'];
    const progressAliases = [
      'chapter',
      'chapitre',
      'progress',
      'read',
      'chapters',
    ];
    final header =
        options.hasHeader ??
        (first.any(titleAliases.contains) &&
            first.any(progressAliases.contains));
    final columns = header
        ? table.first.map((v) => v.toString().trim()).toList()
        : <String>[];
    if (header && columns.toSet().length != columns.length) {
      throw const FormatException('Les noms de colonnes doivent être uniques.');
    }
    int index(List<String> aliases) => first.indexWhere(aliases.contains);
    final titleIndex = options.titleColumn == null
        ? (header ? index(titleAliases) : 0)
        : columns.indexOf(options.titleColumn!);
    final progressIndex = options.progressColumn == null
        ? (header ? index(progressAliases) : 1)
        : columns.indexOf(options.progressColumn!);
    final statusIndex = index(['reading_status', 'status', 'statut']);
    final typeIndex = index(['work_type', 'kind']);
    final comick = header && first.contains('hid') && first.contains('read');
    final rows = <ImportRow>[];
    for (var i = header ? 1 : 0; i < table.length; i++) {
      if (rows.length >= maxRows) {
        throw const FormatException('Trop de lignes.');
      }
      final row = table[i];
      String at(int position) => position < 0 || position >= row.length
          ? ''
          : row[position].toString().trim();
      String named(String key) => at(first.indexOf(key));
      final rawStatus = comick ? named('type') : at(statusIndex);
      final refs = <String, String>{
        if (header && named('entry_id').isNotEmpty) 'entry': named('entry_id'),
        if (comick) 'comick_hid': named('hid'),
        if (header) 'mal_manga': named('mal'),
        if (header) 'anilist_manga': named('anilist'),
        if (header) 'mangaupdates': named('mangaupdates'),
      };
      var title = at(titleIndex);
      if (header &&
          named('manga_export_version') == '1' &&
          named('formula_escaped') == '1' &&
          title.startsWith("'")) {
        title = title.substring(1);
      }
      rows.add(
        _row(
          i + 1,
          title,
          at(progressIndex),
          header ? rawStatus : '',
          options,
          refs: refs,
          workType: header ? at(typeIndex) : '',
          problem: row.length != (header ? columns.length : 2)
              ? 'Nombre de colonnes inattendu.'
              : null,
          extras: header
              ? {'last_read': named('last_read'), 'score': named('rating')}
              : {},
        ),
      );
    }
    return ImportDocument(
      comick
          ? 'Comick CSV'
          : header
          ? 'CSV avec en-tête'
          : 'Texte titre ; chapitre sans en-tête',
      hash,
      rows,
      columns: columns,
    );
  }

  static ImportRow _row(
    int number,
    String title,
    String rawProgress,
    String rawStatus,
    ImportOptions options, {
    Map<String, String> refs = const {},
    Map<String, Object?> extras = const {},
    String? problem,
    String workType = '',
  }) {
    String? progress;
    try {
      progress = Chapter.parse(rawProgress)?.toString();
    } on FormatException catch (error) {
      problem ??= error.message;
    }
    title = title.trim();
    if (title.isEmpty || title.length > 300) {
      problem ??= 'Titre absent ou trop long : revue nécessaire.';
    }
    ReadingStatus? status = options.statusMapping[rawStatus];
    if (rawStatus.isEmpty) {
      status ??= options.status;
    } else {
      final normalized = rawStatus.toLowerCase().replaceAll(
        RegExp(r'[ _-]'),
        '',
      );
      status ??= {
        'reading': ReadingStatus.reading,
        'encours': ReadingStatus.reading,
        'completed': ReadingStatus.completed,
        'terminé': ReadingStatus.completed,
        'planned': ReadingStatus.planned,
        'plantoread': ReadingStatus.planned,
        'àlire': ReadingStatus.planned,
        'paused': ReadingStatus.paused,
        'onhold': ReadingStatus.paused,
        'enpause': ReadingStatus.paused,
        'dropped': ReadingStatus.dropped,
        'abandonné': ReadingStatus.dropped,
      }[normalized];
      if (status == null) problem ??= 'Statut source à mapper : $rawStatus';
    }
    var type = options.type;
    if (workType.isNotEmpty) {
      final found = WorkType.values
          .where((t) => t.code == workType.toUpperCase())
          .firstOrNull;
      if (found == null) {
        problem ??= 'Type non pris en charge : $workType';
      } else {
        type = found;
      }
    }
    final references = <String, String>{};
    for (final ref in refs.entries) {
      var value = ref.value.trim();
      final uri = Uri.tryParse(value);
      if (uri != null && uri.hasAuthority) {
        if (uri.userInfo.isNotEmpty || uri.scheme != 'https') continue;
        final parts = uri.pathSegments;
        final validManga =
            parts.length >= 2 &&
            parts.first == 'manga' &&
            ((ref.key == 'mal_manga' && uri.host == 'myanimelist.net') ||
                (ref.key == 'anilist_manga' && uri.host == 'anilist.co'));
        final validUpdates =
            ref.key == 'mangaupdates' &&
            (uri.host == 'mangaupdates.com' ||
                uri.host == 'www.mangaupdates.com') &&
            parts.length >= 2 &&
            parts.first == 'series';
        if (validManga || validUpdates) {
          value = parts[1];
        } else {
          continue;
        }
      }
      if (value.isEmpty || value == '0') continue;
      if (value.length <= 200 &&
          (!['mal_manga', 'anilist_manga'].contains(ref.key) ||
              RegExp(r'^\d+$').hasMatch(value))) {
        references[ref.key] = value;
      }
    }
    return ImportRow(
      number: number,
      title: title,
      progress: progress,
      status: status,
      type: type,
      references: references,
      problem: problem,
      sourceStatus: rawStatus.isEmpty ? null : rawStatus,
      extras: {
        'parser_version': 1,
        'source_progress': rawProgress,
        'fallback_type': options.type.code,
        'fallback_status': options.status.code,
        'status_mapping': options.statusMapping.map(
          (key, value) => MapEntry(key, value.code),
        ),
        ...extras,
      },
    );
  }
}
