import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'cover_cache.dart';
import 'library_entry.dart';

enum EntryAction { edit, history, delete }

/// Recherche du titre sur le site de lecture habituel.
Uri readingUrl(String title) =>
    Uri.https('comix.li', '/browse', {'q': title, 'sort': 'relevance:desc'});

/// Fiche d'une lecture. Renvoie l'action à poursuivre dans la bibliothèque.
class EntryDialog extends StatefulWidget {
  const EntryDialog({
    super.key,
    required this.entry,
    required this.covers,
    required this.onStep,
    required this.canShowHistory,
    this.openUrl,
  });
  final LibraryEntry entry;
  final CoverCache? covers;
  final bool canShowHistory;

  /// Enregistre un chapitre de plus ou de moins ; null si c'est impossible.
  final Future<LibraryEntry?> Function(LibraryEntry entry, int delta) onStep;
  final Future<bool> Function(Uri url)? openUrl;
  @override
  State<EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<EntryDialog> {
  late LibraryEntry _entry = widget.entry;
  bool _busy = false;
  String? _error;

  Future<void> _step(int delta) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final next = await widget.onStep(_entry, delta);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (next == null) {
        _error = 'Modification non enregistrée. Rouvrez la fiche.';
      } else {
        _entry = next;
      }
    });
  }

  Future<void> _open(Uri url) async {
    var opened = false;
    try {
      opened =
          await (widget.openUrl?.call(url) ??
              launchUrl(url, mode: LaunchMode.externalApplication));
    } catch (_) {}
    if (!opened && mounted) {
      setState(() => _error = 'Impossible d’ouvrir le navigateur.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = _entry;
    final details = entry.details;
    final text = Theme.of(context).textTheme;
    final site = Uri.tryParse(details?.siteUrl ?? '');
    final milli = entry.progress?.milli;
    final facts = [
      entry.type.label,
      if (details?.year != null) '${details!.year}',
      ?details?.publication,
      if (details?.averageScore != null) 'Moyenne ${details!.averageScore} %',
      if (details?.myScore != null)
        'Ma note ${details!.myScore!.toString().replaceFirst(RegExp(r'\.0$'), '')}/10',
    ];
    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 720),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: MediaQuery.sizeOf(context).width < 600 ? 110 : 190,
                      child: AspectRatio(
                        aspectRatio: 2 / 3,
                        child: Cover(url: details?.cover, cache: widget.covers),
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText(entry.title, style: text.headlineSmall),
                        if (details != null && details.otherTitles.isNotEmpty)
                          Text(
                            details.otherTitles.take(2).join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall,
                          ),
                        const SizedBox(height: 8),
                        Text(facts.join(' · ')),
                        const SizedBox(height: 12),
                        Text(entry.status.label, style: text.labelLarge),
                        Text(entry.progressLabel, style: text.titleLarge),
                        if (entry.completion != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: LinearProgressIndicator(
                              value: entry.completion,
                            ),
                          ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            IconButton.outlined(
                              tooltip: 'Retirer un chapitre',
                              onPressed: _busy || milli == null || milli < 1000
                                  ? null
                                  : () => _step(-1),
                              icon: const Icon(Icons.remove),
                            ),
                            const SizedBox(width: 8),
                            IconButton.outlined(
                              tooltip: 'Ajouter un chapitre',
                              onPressed:
                                  _busy ||
                                      milli == null ||
                                      milli > Chapter.maxMilli - 1000
                                  ? null
                                  : () => _step(1),
                              icon: const Icon(Icons.add),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => _open(readingUrl(entry.title)),
                    icon: const Icon(Icons.menu_book),
                    label: const Text('Lire sur comix.li'),
                  ),
                  if (site != null && site.scheme == 'https')
                    OutlinedButton.icon(
                      onPressed: () => _open(site),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('AniList'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context, EntryAction.edit),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Modifier'),
                  ),
                  if (widget.canShowHistory)
                    TextButton(
                      onPressed: () =>
                          Navigator.pop(context, EntryAction.history),
                      child: const Text('Historique'),
                    ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, EntryAction.delete),
                    child: const Text('Supprimer'),
                  ),
                ],
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (details != null && details.genres.isNotEmpty) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final genre in details.genres)
                      Chip(
                        label: Text(genre),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ],
              if (details?.description != null) ...[
                const SizedBox(height: 16),
                SelectableText(details!.description!),
              ],
              const SizedBox(height: 16),
              Text(
                'Les changements faits ici restent dans l’app : AniList n’est pas modifié.',
                style: text.bodySmall,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Fermer'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
