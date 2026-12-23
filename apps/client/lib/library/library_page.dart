import 'dart:async';

import 'package:flutter/material.dart';

import '../catalog/catalog_client.dart';
import '../catalog/catalog_dialog.dart';
import '../imports/import_dialog.dart';
import 'library_entry.dart';
import 'library_repository.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({
    super.key,
    required this.repository,
    this.accountConnected = false,
    this.syncMessage,
    this.syncBusy = false,
    this.onConnect,
    this.onLogout,
    this.onSync,
    this.onChanged,
    this.onHistory,
    this.onTracker,
    this.trackerMessage,
    this.trackerConnected = false,
    this.dataVersion = 0,
    this.catalog,
  });
  final VoidCallback? onTracker;
  final String? trackerMessage;
  final bool trackerConnected;

  /// Change quand la bibliothèque a été modifiée hors de cet écran.
  final int dataVersion;
  final CatalogClient? catalog;
  final bool accountConnected, syncBusy;
  final String? syncMessage;
  final VoidCallback? onConnect, onLogout, onSync, onChanged;
  final ValueChanged<LibraryEntry>? onHistory;
  final LibraryRepository repository;
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final _search = TextEditingController();
  final List<int?> _cursors = [null];
  LibraryPageData? _data;
  Timer? _debounce;
  int _request = 0;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  ReadingStatus? _filter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant LibraryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.syncBusy && !widget.syncBusy) ||
        oldWidget.dataVersion != widget.dataVersion) {
      _load();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      _cursors
        ..clear()
        ..add(null);
    }
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.repository.page(
        before: _cursors.last,
        query: _search.text,
        status: _filter,
        recentFirst: true,
      );
      if (mounted && request == _request) setState(() => _data = data);
    } catch (_) {
      if (mounted && request == _request) {
        setState(
          () => _error = 'Impossible de lire la bibliothèque. Réessayez.',
        );
      }
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  Future<void> _edit([LibraryEntry? entry]) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => EntryEditor(
        repository: widget.repository,
        entry: entry,
        catalog: widget.catalog,
      ),
    );
    if (saved == true && mounted) {
      widget.onChanged?.call();
      await _load(reset: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enregistré sur cet appareil.')),
        );
      }
    }
  }

  Future<void> _step(LibraryEntry entry, int delta) async {
    setState(() => _saving = true);
    try {
      await widget.repository.save(
        entry.draft(
          progress: Chapter.fromMilli(entry.progress!.milli + delta * 1000),
        ),
        original: entry,
      );
      widget.onChanged?.call();
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Modification non enregistrée. Rouvrez la fiche et réessayez.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final disabled = _loading || _saving;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ma bibliothèque'),
        actions: [
          if (widget.onTracker != null)
            IconButton(
              tooltip: 'Suivi AniList',
              icon: Icon(
                widget.trackerConnected
                    ? Icons.auto_mode
                    : Icons.add_link_outlined,
              ),
              onPressed: disabled ? null : widget.onTracker,
            ),
          IconButton(
            tooltip: 'Importer / exporter',
            icon: const Icon(Icons.import_export),
            onPressed: disabled
                ? null
                : () async {
                    await showDialog<void>(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) => ImportDialog(
                        repository: widget.repository,
                        onChanged: () {
                          widget.onChanged?.call();
                          if (mounted) unawaited(_load(reset: true));
                        },
                      ),
                    );
                    if (mounted) await _load(reset: true);
                  },
          ),
          if (widget.onSync != null)
            IconButton(
              tooltip: 'Synchroniser',
              onPressed: widget.syncBusy ? null : widget.onSync,
              icon: const Icon(Icons.sync),
            ),
          if (widget.accountConnected)
            IconButton(
              tooltip: 'Se déconnecter',
              onPressed: widget.syncBusy ? null : widget.onLogout,
              icon: const Icon(Icons.logout),
            )
          else
            IconButton(
              tooltip: 'Se connecter',
              onPressed: widget.onConnect,
              icon: const Icon(Icons.person_outline),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: disabled ? null : () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Ajouter une œuvre'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Vos lectures, à votre rythme.',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    const Text('Enregistré localement • Accessible hors ligne'),
                    const SizedBox(height: 4),
                    Text(
                      widget.syncMessage ?? 'Bibliothèque locale • Connectez un compte pour synchroniser.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (widget.trackerMessage != null)
                      Text(
                        widget.trackerMessage!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _search,
                      decoration: const InputDecoration(
                        labelText: 'Rechercher un titre',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) {
                        _debounce?.cancel();
                        // Invalidate a previous query immediately, before the debounce.
                        _request++;
                        _debounce = Timer(
                          const Duration(milliseconds: 250),
                          () => _load(reset: true),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        spacing: 8,
                        children: [
                          for (final status in [null, ...ReadingStatus.values])
                            ChoiceChip(
                              label: Text(status?.label ?? 'Tout'),
                              selected: _filter == status,
                              onSelected: (_) {
                                _filter = status;
                                _load(reset: true);
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_loading) const LinearProgressIndicator(),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(_error!),
                      TextButton(
                        onPressed: () => _load(),
                        child: const Text('Réessayer'),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: data == null || data.entries.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.auto_stories_outlined, size: 48),
                              const SizedBox(height: 12),
                              Text(
                                _search.text.isEmpty && _filter == null
                                    ? 'Votre bibliothèque commence ici.'
                                    : 'Aucun titre trouvé.',
                              ),
                              if (_search.text.isEmpty && _filter == null)
                                const Text(
                                  'Ajoutez votre première lecture avec le bouton +.',
                                ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: data.entries.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final entry = data.entries[index];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                            title: Text(
                              entry.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${entry.type.label} · ${entry.status.label}\n'
                              '${entry.progress == null ? 'Chapitre non renseigné' : 'Chapitre ${entry.progress}'}',
                            ),
                            isThreeLine: true,
                            onTap: disabled ? null : () => _edit(entry),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                PopupMenuButton<String>(
                                  tooltip: 'Actions sur la lecture',
                                  onSelected: (action) async {
                                    if (action == 'history') {
                                      widget.onHistory?.call(entry);
                                    }
                                    if (action == 'delete') {
                                      final confirmed = await showDialog<bool>(
                                        context: context,
                                        builder: (context) => AlertDialog(
                                          title: const Text(
                                            'Supprimer cette lecture ?',
                                          ),
                                          content: Text(entry.title),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context, false),
                                              child: const Text('Annuler'),
                                            ),
                                            FilledButton(
                                              onPressed: () =>
                                                  Navigator.pop(context, true),
                                              child: const Text('Supprimer'),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirmed == true) {
                                        try {
                                          await widget.repository.delete(entry);
                                          widget.onChanged?.call();
                                          await _load();
                                        } catch (_) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                      'Suppression non enregistrée. Rouvrez la fiche.',
                                                    ),
                                                  ),
                                                );
                                          }
                                        }
                                      }
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    if (widget.onHistory != null)
                                      const PopupMenuItem(
                                        value: 'history',
                                        child: Text('Historique'),
                                      ),
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Supprimer'),
                                    ),
                                  ],
                                ),
                                IconButton(
                                  tooltip:
                                      'Retirer un chapitre à ${entry.title}',
                                  onPressed:
                                      disabled ||
                                          entry.progress == null ||
                                          entry.progress!.milli < 1000
                                      ? null
                                      : () => _step(entry, -1),
                                  icon: const Icon(Icons.remove),
                                ),
                                IconButton(
                                  tooltip:
                                      'Ajouter un chapitre à ${entry.title}',
                                  onPressed:
                                      disabled ||
                                          entry.progress == null ||
                                          entry.progress!.milli >
                                              Chapter.maxMilli - 1000
                                      ? null
                                      : () => _step(entry, 1),
                                  icon: const Icon(Icons.add),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              if (data != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        tooltip: 'Page précédente',
                        onPressed: disabled || _cursors.length == 1
                            ? null
                            : () {
                                _cursors.removeLast();
                                _load();
                              },
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Flexible(
                        child: Text(
                          '${data.total} œuvre${data.total == 1 ? '' : 's'} · Page ${_cursors.length}',
                        ),
                      ),
                      IconButton(
                        tooltip: 'Page suivante',
                        onPressed: disabled || !data.hasMore
                            ? null
                            : () {
                                _cursors.add(data.entries.last.position);
                                _load();
                              },
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class EntryEditor extends StatefulWidget {
  const EntryEditor({
    super.key,
    required this.repository,
    this.entry,
    this.catalog,
  });
  final CatalogClient? catalog;
  final LibraryRepository repository;
  final LibraryEntry? entry;
  @override
  State<EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends State<EntryEditor> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.entry?.title);
  late final _chapter = TextEditingController(
    text: widget.entry?.progress?.toString(),
  );
  late WorkType _type = widget.entry?.type ?? WorkType.manga;
  late ReadingStatus _status = widget.entry?.status ?? ReadingStatus.planned;
  bool _saving = false;
  String? _error;
  CatalogWork? _work;

  @override
  void dispose() {
    _title.dispose();
    _chapter.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final work = await showDialog<CatalogWork>(
      context: context,
      builder: (_) =>
          CatalogDialog(client: widget.catalog!, initial: _title.text),
    );
    if (work == null || !mounted) return;
    final known = await widget.repository.entryForReferences(work.references);
    if (!mounted) return;
    setState(() {
      if (known != null) {
        _error =
            'Déjà dans votre bibliothèque : « ${known.title} », '
            '${known.progress == null ? 'chapitre non renseigné' : 'chapitre ${known.progress}'}.';
        return;
      }
      _error = null;
      _work = work;
      _title.text = work.title;
      _type = work.type;
    });
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final draft = EntryDraft(
        title: _title.text,
        type: _type,
        status: _status,
        progress: Chapter.parse(_chapter.text),
      );
      final work = _work;
      if (work == null) {
        await widget.repository.save(draft, original: widget.entry);
      } else {
        await widget.repository.createFromCatalog(draft, work.references);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Enregistrement impossible. Vos saisies sont conservées. '
              'Si la fiche a changé, annulez puis rouvrez-la.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      scrollable: true,
      title: Text(widget.entry == null ? 'Ajouter une œuvre' : 'Ma lecture'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _title,
                enabled: !_saving,
                autofocus: true,
                maxLength: 300,
                decoration: const InputDecoration(labelText: 'Titre'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Indiquez un titre.' : null,
              ),
              const SizedBox(height: 12),
              if (widget.entry == null && widget.catalog != null) ...[
                OutlinedButton.icon(
                  onPressed: _saving ? null : _choose,
                  icon: const Icon(Icons.travel_explore),
                  label: const Text('Chercher dans le catalogue'),
                ),
                const SizedBox(height: 12),
              ],
              DropdownButtonFormField<WorkType>(
                key: ValueKey(_type),
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Type'),
                items: WorkType.values
                    .map(
                      (v) => DropdownMenuItem(value: v, child: Text(v.label)),
                    )
                    .toList(),
                onChanged: _saving ? null : (v) => setState(() => _type = v!),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<ReadingStatus>(
                initialValue: _status,
                decoration: const InputDecoration(
                  labelText: 'Statut de lecture',
                ),
                items: ReadingStatus.values
                    .map(
                      (v) => DropdownMenuItem(value: v, child: Text(v.label)),
                    )
                    .toList(),
                onChanged: _saving ? null : (v) => setState(() => _status = v!),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _chapter,
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Chapitre',
                  helperText: 'Vide = inconnu · Exemples : 20 ou 20,5',
                ),
                validator: (v) {
                  try {
                    Chapter.parse(v ?? '');
                    return null;
                  } on FormatException catch (e) {
                    return e.message;
                  }
                },
              ),
              const SizedBox(height: 16),
              if (_work != null)
                const Text('Œuvre reliée au catalogue.')
              else if (widget.entry == null)
                const Text('Titre libre, non relié au catalogue.'),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Enregistrement…' : 'Enregistrer'),
        ),
      ],
    ),
  );
}
