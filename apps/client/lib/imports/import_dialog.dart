import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../library/library_entry.dart';
import '../library/library_repository.dart';
import 'import_export.dart';
import 'import_parser.dart';

class ImportDialog extends StatefulWidget {
  const ImportDialog({
    super.key,
    required this.repository,
    required this.onChanged,
  });
  final LibraryRepository repository;
  final VoidCallback onChanged;
  @override
  State<ImportDialog> createState() => _ImportDialogState();
}

String _label(String value) =>
    const {
      'PREVIEW': 'à confirmer',
      'RUNNING': 'en cours',
      'CANCELLED': 'interrompu',
      'COMPLETE': 'terminé',
      'NEW': 'nouvelles',
      'EXISTING': 'existantes (conservées sauf sélection)',
      'REVIEW': 'à vérifier',
      'GROUPED': 'regroupées par identifiant',
      'APPLIED': 'enregistrées',
      'SKIPPED': 'conservées',
      'READY_CREATE': 'ajouts en attente',
      'READY_UPDATE': 'modifications choisies en attente',
    }[value] ??
    value;

class _ImportDialogState extends State<ImportDialog> {
  List<Uint8List> _files = [];
  ImportDocument? _document;
  ImportOptions _options = const ImportOptions();
  String? _job, _error;
  Map<String, Object?>? _summary, _backupManifest;
  List<Map<String, Object?>> _rows = [];
  List<Map<String, Object?>> _jobs = [];
  final List<int> _pages = [0];
  bool _busy = false, _running = false, _backupFromOtherSpace = false;
  @override
  void initState() {
    super.initState();
    _recent();
  }

  Future<void> _recent() async {
    final jobs = await widget.repository.importJobs();
    if (mounted) setState(() => _jobs = jobs);
  }

  Future<void> _load() async {
    if (_job == null) return;
    final summary = await widget.repository.importSummary(_job!);
    final rows = await widget.repository.importPage(_job!, after: _pages.last);
    final manifest = await widget.repository.importBackupManifest(_job!);
    final otherSpace =
        manifest != null &&
        !await widget.repository.backupOriginMatches(
          Map<String, Object?>.from(manifest['origin'] as Map),
        );
    if (mounted) {
      setState(() {
        _summary = summary;
        _rows = rows;
        _backupManifest = manifest;
        _backupFromOtherSpace = otherSpace;
      });
    }
  }

  Future<void> _pick() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'txt', 'xml', 'json'],
      );
      if (files.isEmpty) return;
      final buffers = <Uint8List>[];
      var size = 0;
      for (final file in files) {
        final bytes = BytesBuilder(copy: false);
        await for (final chunk in file.readAsByteStream()) {
          size += chunk.length;
          if (size > ImportParser.maxBytes) {
            throw const FormatException('Sélection limitée à 20 Mio au total.');
          }
          bytes.add(chunk);
        }
        buffers.add(bytes.takeBytes());
      }
      _files = buffers;
      _options = const ImportOptions();
      await _parse();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is FormatException
              ? error.message
              : 'Fichier illisible ou format non pris en charge.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _parse() async {
    final documents = <ImportDocument>[];
    for (final bytes in _files) {
      documents.add(await ImportParser.parse(bytes, options: _options));
    }
    if (documents.any((d) => d.backupBytes != null) && documents.length != 1) {
      throw const FormatException(
        'Restaurez une seule sauvegarde à la fois, sans autre fichier.',
      );
    }
    final rows = <ImportRow>[];
    for (final doc in documents) {
      for (final row in doc.rows) {
        rows.add(
          ImportRow(
            number: rows.length + 1,
            title: row.title,
            progress: row.progress,
            status: row.status,
            type: row.type,
            references: row.references,
            problem: row.problem,
            sourceStatus: row.sourceStatus,
            extras: {
              ...row.extras,
              'source_hash': doc.hash,
              'source_row': row.number,
            },
          ),
        );
      }
    }
    if (rows.length > ImportParser.maxRows) {
      throw const FormatException('Sélection limitée à 20 000 lignes.');
    }
    final hash = sha256
        .convert(utf8.encode(documents.map((d) => d.hash).join(':')))
        .toString();
    final document = ImportDocument(
      documents.map((d) => d.format).join(' + '),
      hash,
      rows,
      columns: documents.length == 1 ? documents.single.columns : [],
      backupBytes: documents.length == 1 ? documents.single.backupBytes : null,
      backupManifest: documents.length == 1
          ? documents.single.backupManifest
          : null,
    );
    final otherSpace =
        document.backupManifest != null &&
        !await widget.repository.backupOriginMatches(
          Map<String, Object?>.from(document.backupManifest!['origin'] as Map),
        );
    final job = await widget.repository.stageImport(
      hash,
      document.format,
      rows.map((r) => r.toJson()).toList(),
      backupBytes: document.backupBytes,
    );
    _document = document;
    _backupFromOtherSpace = otherSpace;
    _job = job;
    _pages
      ..clear()
      ..add(0);
    await _load();
    await _recent();
  }

  Future<void> _reparse(ImportOptions options) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _options = ImportOptions(
        type: options.type,
        status: options.status,
        statusMapping: options.statusMapping,
        titleColumn: options.titleColumn,
        progressColumn: options.progressColumn,
        hasHeader: options.hasHeader ?? _options.hasHeader,
      );
      await _parse();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Mapping invalide. Vérifiez les colonnes et les statuts.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run({bool resume = false}) async {
    setState(() {
      _running = true;
      _error = null;
    });
    try {
      if (_summary!['phase'] == 'PREVIEW') {
        await widget.repository.confirmImport(_job!);
      } else if (resume) {
        await widget.repository.resumeImport(_job!);
      }
      while (_running && mounted) {
        final count = await widget.repository.applyImportBatch(_job!);
        await _load();
        widget.onChanged();
        if (count == 0 || _summary!['phase'] != 'RUNNING') break;
        await Future<void>.delayed(Duration.zero);
      }
      await _recent();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Import interrompu. Les lots enregistrés sont conservés ; vous pouvez reprendre.',
        );
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _associate(Map<String, Object?> row) async {
    final raw = jsonDecode(row['raw_json'] as String) as Map;
    final search = TextEditingController(text: raw['title'] as String);
    var result = await widget.repository.page(query: search.text);
    if (!mounted) {
      search.dispose();
      return;
    }
    final target = await showDialog<LibraryEntry>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Choisir une lecture existante'),
          content: SizedBox(
            width: 460,
            height: 360,
            child: Column(
              children: [
                TextField(
                  controller: search,
                  decoration: const InputDecoration(labelText: 'Rechercher'),
                  onSubmitted: (value) async {
                    final page = await widget.repository.page(query: value);
                    if (context.mounted) update(() => result = page);
                  },
                ),
                Expanded(
                  child: ListView(
                    children: [
                      for (final entry in result.entries)
                        ListTile(
                          title: Text(entry.title),
                          subtitle: Text(
                            '${entry.type.label} · chapitre ${entry.progress ?? "inconnu"}',
                          ),
                          onTap: () => Navigator.pop(context, entry),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
          ],
        ),
      ),
    );
    search.dispose();
    if (target != null) {
      try {
        await widget.repository.assignImportTarget(
          _job!,
          row['row_number'] as int,
          target,
        );
        await _load();
      } catch (_) {
        if (mounted) {
          setState(
            () => _error = 'Association non enregistrée. La fiche a peut-être changé ; vérifiez le fichier et recommencez.',
          );
        }
      }
    }
  }

  Future<void> _export({bool backup = false}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = backup
          ? await widget.repository.exportPrivateBackup()
          : await exportLibraryCsv(widget.repository);
      await FilePicker.saveFile(
        fileName: backup
            ? 'bibliotheque.manga-backup.json'
            : 'bibliotheque.csv',
        bytes: Uint8List.fromList(utf8.encode(data)),
        mimeType: backup ? 'application/json' : 'text/csv',
      );
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is FormatException
              ? error.message
              : 'Export impossible. Vos lectures restent enregistrées.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phase = _summary?['phase'];
    final preview = phase == 'PREVIEW';
    final unknown =
        _document?.rows
            .where(
              (r) =>
                  r.sourceStatus != null &&
                  (r.status == null ||
                      _options.statusMapping.containsKey(r.sourceStatus)),
            )
            .map((r) => r.sourceStatus!)
            .toSet()
            .toList() ??
        <String>[];
    return PopScope(
      canPop: !_running,
      child: AlertDialog(
        title: const Text('Importer / exporter la bibliothèque'),
        content: SizedBox(
          width: 720,
          height: 540,
          child: ListView(
            children: [
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busy || _running ? null : _pick,
                    icon: const Icon(Icons.file_open),
                    label: const Text('Choisir des fichiers'),
                  ),
                  TextButton(
                    onPressed: _busy || _running ? null : () => _export(),
                    child: const Text('Exporter en CSV'),
                  ),
                  TextButton(
                    onPressed: _busy || _running
                        ? null
                        : () => _export(backup: true),
                    child: const Text('Sauvegarder en JSON'),
                  ),
                ],
              ),
              const Text(
                'Les nouvelles entrées sont initialisées au maximum comparable. Les lectures existantes restent inchangées, sauf celles que vous cochez explicitement. Aucun rapprochement automatique par titre.',
              ),
              if (_error != null) Text(_error!),
              if (_busy || _running) const LinearProgressIndicator(),
              if (_backupManifest != null)
                Text(
                  'Sauvegarde du ${_backupManifest!['exported_at']} · ${_backupFromOtherSpace
                      ? 'autre espace ou compte'
                      : (_backupManifest!['origin'] as Map)['kind'] == 'LOCAL'
                      ? 'espace local'
                      : 'compte courant'}. Les lectures existantes restent conservées sauf sélection. Cocher rétablit la fiche complète, y compris un chapitre inconnu. Les entrées supprimées restent protégées. La provenance des anciens imports est conservée sans les relancer.',
                ),
              if (_document != null &&
                  _document!.backupBytes == null &&
                  preview)
                SizedBox(
                  height: 110,
                  child: SingleChildScrollView(
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        if (_files.length == 1 &&
                            (_document!.format.startsWith('CSV') ||
                                _document!.format.startsWith('Texte')))
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Checkbox(
                                value: _document!.columns.isNotEmpty,
                                onChanged: _busy
                                    ? null
                                    : (value) => unawaited(
                                        _reparse(
                                          ImportOptions(
                                            type: _options.type,
                                            status: _options.status,
                                            statusMapping:
                                                _options.statusMapping,
                                            hasHeader: value,
                                          ),
                                        ),
                                      ),
                              ),
                              const Text('Première ligne = en-tête'),
                            ],
                          ),
                        DropdownButton<WorkType>(
                          value: _options.type,
                          items: [
                            for (final value in WorkType.values)
                              DropdownMenuItem(
                                value: value,
                                child: Text('Type absent : ${value.label}'),
                              ),
                          ],
                          onChanged: _busy
                              ? null
                              : (type) {
                                  if (type != null) {
                                    unawaited(
                                      _reparse(
                                        ImportOptions(
                                          type: type,
                                          status: _options.status,
                                          statusMapping: _options.statusMapping,
                                          titleColumn: _options.titleColumn,
                                          progressColumn:
                                              _options.progressColumn,
                                        ),
                                      ),
                                    );
                                  }
                                },
                        ),
                        DropdownButton<ReadingStatus>(
                          value: _options.status,
                          items: [
                            for (final value in ReadingStatus.values)
                              DropdownMenuItem(
                                value: value,
                                child: Text('Statut absent : ${value.label}'),
                              ),
                          ],
                          onChanged: _busy
                              ? null
                              : (status) {
                                  if (status != null) {
                                    unawaited(
                                      _reparse(
                                        ImportOptions(
                                          type: _options.type,
                                          status: status,
                                          statusMapping: _options.statusMapping,
                                          titleColumn: _options.titleColumn,
                                          progressColumn:
                                              _options.progressColumn,
                                        ),
                                      ),
                                    );
                                  }
                                },
                        ),
                        if (_document!.columns.isNotEmpty)
                          for (final field in ['title', 'progress'])
                            DropdownButton<String>(
                              hint: Text(
                                field == 'title'
                                    ? 'Colonne titre'
                                    : 'Colonne chapitre',
                              ),
                              value: field == 'title'
                                  ? _options.titleColumn
                                  : _options.progressColumn,
                              items: [
                                for (final column in _document!.columns)
                                  DropdownMenuItem(
                                    value: column,
                                    child: Text(column),
                                  ),
                              ],
                              onChanged: _busy
                                  ? null
                                  : (value) => unawaited(
                                      _reparse(
                                        ImportOptions(
                                          type: _options.type,
                                          status: _options.status,
                                          statusMapping: _options.statusMapping,
                                          titleColumn: field == 'title'
                                              ? value
                                              : _options.titleColumn,
                                          progressColumn: field == 'progress'
                                              ? value
                                              : _options.progressColumn,
                                        ),
                                      ),
                                    ),
                            ),
                        for (final code in unknown)
                          DropdownButton<ReadingStatus>(
                            hint: Text('Statut source $code'),
                            value: _options.statusMapping[code],
                            items: [
                              for (final value in ReadingStatus.values)
                                DropdownMenuItem(
                                  value: value,
                                  child: Text('$code → ${value.label}'),
                                ),
                            ],
                            onChanged: _busy
                                ? null
                                : (value) {
                                    if (value != null) {
                                      unawaited(
                                        _reparse(
                                          ImportOptions(
                                            type: _options.type,
                                            status: _options.status,
                                            statusMapping: {
                                              ..._options.statusMapping,
                                              code: value,
                                            },
                                            titleColumn: _options.titleColumn,
                                            progressColumn:
                                                _options.progressColumn,
                                          ),
                                        ),
                                      );
                                    }
                                  },
                          ),
                      ],
                    ),
                  ),
                ),
              if (_summary != null)
                Text(
                  '${_summary!['total']} lignes · ${(_summary!['counts'] as Map).entries.map((e) => '${e.value} ${_label(e.key.toString())}').join(' · ')}',
                ),
              if (_summary == null && _jobs.isNotEmpty) ...[
                for (final job in _jobs)
                  ListTile(
                    title: Text('${job['format']}'),
                    subtitle: Text(
                      '${job['created_at']} · ${_label(job['phase'] as String)}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      _job = job['id'] as String;
                      _document = null;
                      _pages
                        ..clear()
                        ..add(0);
                      await _load();
                    },
                  ),
              ] else ...[
                for (final row in _rows)
                  Builder(
                    builder: (context) {
                      final raw = jsonDecode(row['raw_json'] as String) as Map;
                      return ListTile(
                        title: Text('${row['row_number']}. ${raw['title']}'),
                        subtitle: Text(
                          'Chapitre ${raw['progress'] ?? "inconnu"} · ${row['message'] ?? _label(row['state'] as String)}',
                        ),
                        leading: preview && row['state'] == 'EXISTING'
                            ? Checkbox(
                                value: row['selected'] == 1,
                                onChanged: _busy
                                    ? null
                                    : (selected) async {
                                        await widget.repository.selectImportRow(
                                          _job!,
                                          row['row_number'] as int,
                                          selected ?? false,
                                        );
                                        await _load();
                                      },
                              )
                            : null,
                        trailing: preview && row['state'] == 'NEW'
                            ? TextButton(
                                onPressed: _busy ? null : () => _associate(row),
                                child: const Text('Associer'),
                              )
                            : null,
                      );
                    },
                  ),
              ],
              if (_rows.isNotEmpty)
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton(
                      onPressed: _busy || _running || _pages.length == 1
                          ? null
                          : () {
                              _pages.removeLast();
                              unawaited(_load());
                            },
                      child: const Text('Précédent'),
                    ),
                    Text('Page ${_pages.length}'),
                    TextButton(
                      onPressed: _busy || _running || _rows.length < 50
                          ? null
                          : () {
                              _pages.add(_rows.last['row_number'] as int);
                              unawaited(_load());
                            },
                      child: const Text('Suivant'),
                    ),
                  ],
                ),
            ],
          ),
        ),
        actions: [
          if (_running)
            TextButton(
              onPressed: () async {
                _running = false;
                await widget.repository.cancelImport(_job!);
                await _load();
              },
              child: const Text('Arrêter après le lot'),
            ),
          if (preview)
            FilledButton(
              onPressed: _busy || _running || _error != null
                  ? null
                  : () => _run(),
              child: const Text('Confirmer les ajouts et choix'),
            ),
          if (phase == 'CANCELLED' || phase == 'RUNNING')
            FilledButton(
              onPressed: _busy || _running ? null : () => _run(resume: true),
              child: const Text('Reprendre'),
            ),
          TextButton(
            onPressed: _running ? null : () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }
}
