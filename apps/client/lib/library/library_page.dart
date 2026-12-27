import 'dart:async';

import 'package:flutter/material.dart';

import '../catalog/catalog_client.dart';
import '../catalog/catalog_dialog.dart';
import '../imports/import_dialog.dart';
import 'cover_cache.dart';
import 'entry_dialog.dart';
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
    this.covers,
  });
  final CoverCache? covers;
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
        covers: widget.covers,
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

  Future<LibraryEntry?> _step(LibraryEntry entry, int delta) async {
    try {
      final saved = await widget.repository.save(
        entry.draft(
          progress: Chapter.fromMilli(entry.progress!.milli + delta * 1000),
        ),
        original: entry,
      );
      widget.onChanged?.call();
      if (mounted) await _load();
      return saved.withDetails(entry.details);
    } catch (_) {
      return null;
    }
  }

  Future<void> _open(LibraryEntry entry) async {
    var current = entry;
    final action = await showDialog<EntryAction>(
      context: context,
      builder: (_) => EntryDialog(
        entry: entry,
        covers: widget.covers,
        canShowHistory: widget.onHistory != null,
        onStep: (entry, delta) async {
          final next = await _step(entry, delta);
          if (next != null) current = next;
          return next;
        },
      ),
    );
    if (!mounted) return;
    switch (action) {
      case EntryAction.edit:
        await _edit(current);
      case EntryAction.history:
        widget.onHistory?.call(current);
      case EntryAction.delete:
        await _delete(current);
      case null:
    }
  }

  Future<void> _delete(LibraryEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer cette lecture ?'),
        content: Text(entry.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.repository.delete(entry);
      widget.onChanged?.call();
      if (mounted) await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Suppression non enregistrée. Rouvrez la fiche.'),
          ),
        );
      }
    }
  }

  Future<void> _import() async {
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
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final status = [?widget.syncMessage, ?widget.trackerMessage].join(' • ');
    final filtered = _search.text.isNotEmpty || _filter != null;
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
              onPressed: _loading ? null : widget.onTracker,
            ),
          if (widget.onSync != null)
            IconButton(
              tooltip: 'Synchroniser',
              onPressed: widget.syncBusy ? null : widget.onSync,
              icon: const Icon(Icons.sync),
            ),
          IconButton(
            tooltip: 'Importer / exporter',
            icon: const Icon(Icons.import_export),
            onPressed: _loading ? null : _import,
          ),
          if (widget.accountConnected)
            IconButton(
              tooltip: 'Se déconnecter',
              onPressed: widget.syncBusy ? null : widget.onLogout,
              icon: const Icon(Icons.logout),
            )
          else if (widget.onConnect != null)
            IconButton(
              tooltip: 'Se connecter',
              onPressed: widget.onConnect,
              icon: const Icon(Icons.person_outline),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loading ? null : () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Ajouter une œuvre'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _search,
                  decoration: const InputDecoration(
                    labelText: 'Rechercher un titre',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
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
                if (status.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      status,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
          if (_loading && data == null) const LinearProgressIndicator(),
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
            child: data == null
                ? const SizedBox()
                : data.entries.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.auto_stories_outlined, size: 48),
                          const SizedBox(height: 12),
                          Text(
                            filtered
                                ? 'Aucun titre trouvé.'
                                : 'Votre bibliothèque commence ici.',
                          ),
                          if (!filtered)
                            const Text(
                              'Reliez AniList avec l’icône de lien, ou ajoutez une œuvre.',
                              textAlign: TextAlign.center,
                            ),
                        ],
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 190,
                          mainAxisExtent: 350,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                        ),
                    itemCount: data.entries.length,
                    itemBuilder: (context, index) {
                      final entry = data.entries[index];
                      return EntryCard(
                        key: ValueKey(entry.id),
                        entry: entry,
                        covers: widget.covers,
                        onTap: () => _open(entry),
                      );
                    },
                  ),
          ),
          if (data != null)
            Padding(
              // Laisse la place au bouton d'ajout.
              padding: const EdgeInsets.fromLTRB(8, 8, 210, 20),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Page précédente',
                    onPressed: _loading || _cursors.length == 1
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
                    onPressed: _loading || !data.hasMore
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
    );
  }
}

class EntryCard extends StatelessWidget {
  const EntryCard({
    super.key,
    required this.entry,
    required this.covers,
    required this.onTap,
  });
  final LibraryEntry entry;
  final CoverCache? covers;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Cover(url: entry.details?.cover, cache: covers),
            ),
            LinearProgressIndicator(value: entry.completion ?? 0, minHeight: 3),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Deux lignes réservées : les cartes restent alignées.
                  Text(
                    '${entry.title}\n',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall,
                  ),
                  for (final line in [
                    entry.progressLabel,
                    '${entry.type.label} · ${entry.status.label}',
                  ])
                    Text(
                      line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall,
                    ),
                ],
              ),
            ),
          ],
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
    this.covers,
  });
  final CoverCache? covers;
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
      builder: (_) => CatalogDialog(
        client: widget.catalog!,
        covers: widget.covers,
        initial: _title.text,
      ),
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
        await widget.repository.createFromCatalog(
          draft,
          work.references,
          details: work.details,
        );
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
