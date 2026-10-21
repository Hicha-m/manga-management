import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../library/library_entry.dart';

class DecodedBackup {
  const DecodedBackup(
    this.manifest,
    this.entries,
    this.sources,
    this.provenance,
    this.hash,
  );
  final Map<String, Object?> manifest;
  final List<Map<String, Object?>> entries, sources;
  final String provenance, hash;
}

/// Portable, private data only. File names are identifiers, never disk paths.
abstract final class BackupFormat {
  static const name = 'manga-management.backup';
  static const maxBytes = 20 * 1024 * 1024;
  static const maxEntries = 20000;
  static const maxSources = 140000;
  static const maxHistory = 100000;
  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );
  static const _names = ['library.jsonl', 'sources.jsonl', 'imports.jsonl'];

  static String encode({
    required List<Map<String, Object?>> entries,
    required List<Map<String, Object?>> sources,
    required List<Map<String, Object?>> history,
    required Map<String, Object?> origin,
    DateTime? now,
  }) {
    final files = <String, String>{};
    final manifestFiles = <Map<String, Object?>>[];
    final groups = [entries, sources, history];
    for (var i = 0; i < _names.length; i++) {
      final text = groups[i].map(jsonEncode).join('\n');
      final bytes = utf8.encode(text);
      files[_names[i]] = text;
      manifestFiles.add({
        'name': _names[i],
        'rows': groups[i].length,
        'bytes': bytes.length,
        'sha256': sha256.convert(bytes).toString(),
      });
    }
    final output = jsonEncode({
      'format': name,
      'manifest': {
        'schema_version': 1,
        'exported_at': (now ?? DateTime.now()).toUtc().toIso8601String(),
        'origin': origin,
        'scope': 'ACTIVE_LIBRARY_WITH_IMPORT_PROVENANCE',
        'files': manifestFiles,
      },
      'files': files,
    });
    if (utf8.encode(output).length > maxBytes) {
      throw const FormatException(
        'Sauvegarde limitée à 20 Mio ; aucun fichier partiel créé.',
      );
    }
    decode(
      utf8.encode(output),
    ); // Also validate our own exported representation.
    return output;
  }

  static DecodedBackup decode(List<int> bytes) {
    try {
      return _decode(bytes);
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Structure de sauvegarde invalide.');
    }
  }

  static DecodedBackup _decode(List<int> bytes) {
    if (bytes.length > maxBytes) {
      throw const FormatException('Sauvegarde limitée à 20 Mio.');
    }
    final root = jsonDecode(utf8.decode(bytes)) as Map;
    if (root['format'] != name ||
        root.keys.toSet().difference({
          'format',
          'manifest',
          'files',
        }).isNotEmpty) {
      throw const FormatException('Format de sauvegarde non reconnu.');
    }
    final manifest = Map<String, Object?>.from(root['manifest'] as Map);
    if (manifest['schema_version'] != 1) {
      throw const FormatException('Version de sauvegarde non prise en charge.');
    }
    if (manifest.keys.toSet().difference({
          'schema_version',
          'exported_at',
          'origin',
          'scope',
          'files',
        }).isNotEmpty ||
        manifest['scope'] != 'ACTIVE_LIBRARY_WITH_IMPORT_PROVENANCE') {
      throw const FormatException('Périmètre de sauvegarde invalide.');
    }
    final date = DateTime.tryParse(manifest['exported_at'] as String);
    if (date == null || !date.isUtc) {
      throw const FormatException('Date de sauvegarde invalide.');
    }
    final origin = manifest['origin'] as Map;
    if (origin.keys.toSet().difference({
          'kind',
          'account_id',
          'server',
        }).isNotEmpty ||
        !['LOCAL', 'ACCOUNT'].contains(origin['kind'])) {
      throw const FormatException('Origine invalide.');
    }
    final server = origin['kind'] == 'ACCOUNT'
        ? Uri.tryParse(origin['server'] as String)
        : null;
    if ((origin['kind'] == 'LOCAL' && origin.length != 1) ||
        (origin['kind'] == 'ACCOUNT' &&
            (!_uuid.hasMatch(origin['account_id'] as String) ||
                server == null ||
                !server.hasAuthority ||
                server.userInfo.isNotEmpty ||
                server.hasQuery ||
                server.hasFragment ||
                !['https', 'http'].contains(server.scheme)))) {
      throw const FormatException('Compte source invalide.');
    }
    final files = Map<String, Object?>.from(root['files'] as Map);
    if (files.length != 3 ||
        files.keys.toSet().difference(_names.toSet()).isNotEmpty) {
      throw const FormatException('Fichiers de sauvegarde inattendus.');
    }
    final declared = manifest['files'] as List;
    if (declared.length != 3) {
      throw const FormatException('Manifeste incomplet.');
    }
    final decoded = <String, List<Map<String, Object?>>>{};
    final seen = <String>{};
    for (final item in declared) {
      final record = item as Map;
      final file = record['name'] as String;
      if (!_names.contains(file) ||
          !seen.add(file) ||
          record.keys.toSet().difference({
            'name',
            'rows',
            'bytes',
            'sha256',
          }).isNotEmpty) {
        throw const FormatException('Manifeste de fichier invalide.');
      }
      final content = files[file] as String;
      final contentBytes = utf8.encode(content);
      if (record['bytes'] != contentBytes.length ||
          record['sha256'] != sha256.convert(contentBytes).toString()) {
        throw const FormatException(
          'Sauvegarde altérée : contrôle d’intégrité échoué.',
        );
      }
      final limit = file == 'sources.jsonl'
          ? maxSources
          : file == 'library.jsonl'
          ? maxEntries
          : maxHistory;
      if (record['rows'] is! int ||
          (record['rows'] as int) < 0 ||
          (record['rows'] as int) > limit) {
        throw const FormatException('Trop de lignes dans la sauvegarde.');
      }
      final lines = content.isEmpty
          ? <String>[]
          : const LineSplitter().convert(content);
      if (lines.length != record['rows']) {
        throw const FormatException('Nombre de lignes incohérent.');
      }
      decoded[file] = lines
          .map((line) => Map<String, Object?>.from(jsonDecode(line) as Map))
          .toList();
    }
    final entries = decoded['library.jsonl']!;
    final ids = <String>{};
    for (final entry in entries) {
      final id = entry['id'] as String;
      if (!_uuid.hasMatch(id) ||
          !ids.add(id) ||
          entry.keys.toSet().difference({
            'id',
            'title',
            'type',
            'status',
            'progress',
            'modified_at',
          }).isNotEmpty) {
        throw const FormatException('Entrée ou identifiant invalide/dupliqué.');
      }
      final title = entry['title'] as String;
      if (title.trim().isEmpty ||
          title != title.trim() ||
          title.length > 300 ||
          !WorkType.values.any((t) => t.code == entry['type']) ||
          !ReadingStatus.values.any((s) => s.code == entry['status'])) {
        throw const FormatException('Fiche de sauvegarde invalide.');
      }
      if (entry['progress'] != null && entry['progress'] is! String) {
        throw const FormatException('Chapitre invalide.');
      }
      Chapter.parse(entry['progress'] as String? ?? '');
      if (DateTime.tryParse(entry['modified_at'] as String) == null) {
        throw const FormatException('Date de modification invalide.');
      }
    }
    final sources = decoded['sources.jsonl']!;
    final bindings = <String>{};
    for (final source in sources) {
      final namespace = source['namespace'] as String;
      final value = source['external_id'] as String;
      if (source.keys.toSet().difference({
            'namespace',
            'external_id',
            'entity_id',
          }).isNotEmpty ||
          ![
            'entry',
            'mal_manga',
            'anilist_manga',
            'comick_hid',
            'comick_internal',
            'mangaupdates',
          ].contains(namespace) ||
          value.isEmpty ||
          value.length > 200 ||
          value.contains(RegExp(r'[\x00-\x1f]')) ||
          (namespace == 'entry' && !_uuid.hasMatch(value.toLowerCase())) ||
          (['mal_manga', 'anilist_manga'].contains(namespace) &&
              !RegExp(r'^\d+$').hasMatch(value)) ||
          !ids.contains(source['entity_id']) ||
          !bindings.add('$namespace\u0000$value')) {
        throw const FormatException(
          'Association de source invalide/dupliquée.',
        );
      }
    }
    for (final row in decoded['imports.jsonl']!) {
      // Archived provenance is retained as data, never replayed as SQL/operations.
      if (row.keys.toSet().difference({'job', 'row'}).isNotEmpty ||
          row['job'] is! Map ||
          row['row'] is! Map) {
        throw const FormatException('Provenance d’import invalide.');
      }
    }
    return DecodedBackup(
      manifest,
      entries,
      sources,
      files['imports.jsonl'] as String,
      sha256.convert(bytes).toString(),
    );
  }
}
