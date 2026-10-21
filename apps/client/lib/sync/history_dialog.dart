import 'package:flutter/material.dart';

import '../library/library_entry.dart';
import 'api_connection.dart';

class HistoryDialog extends StatefulWidget {
  const HistoryDialog({
    super.key,
    required this.api,
    required this.entryId,
    required this.onReuse,
  });
  final ApiConnection api;
  final String entryId;
  final Future<void> Function(Map<String, Object?> candidate) onReuse;
  @override
  State<HistoryDialog> createState() => _HistoryDialogState();
}

class _HistoryDialogState extends State<HistoryDialog> {
  final List<String?> _pages = [null];
  late Future<Map<String, Object?>> _page = _load();
  bool _saving = false;
  String? _error;
  Future<Map<String, Object?>> _load() => widget.api.request(
    'library/entries/${widget.entryId}/history${_pages.last == null ? '' : '?before=${Uri.encodeComponent(_pages.last!)}'}',
  );
  String _describe(Map<String, Object?> values) => values.entries
      .map((field) {
        final label =
            {
              'title': 'Titre',
              'type': 'Type',
              'status': 'Statut',
              'progress': 'Chapitre',
            }[field.key] ??
            field.key;
        Object? value = field.value;
        if (field.key == 'status') {
          value =
              ReadingStatus.values
                  .where((v) => v.code == value)
                  .firstOrNull
                  ?.label ??
              value;
        }
        if (field.key == 'type') {
          value =
              WorkType.values
                  .where((v) => v.code == value)
                  .firstOrNull
                  ?.label ??
              value;
        }
        return '$label : ${value ?? 'non renseigné'}';
      })
      .join(' · ');
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Historique des modifications'),
    content: SizedBox(
      width: 540,
      height: 420,
      child: FutureBuilder<Map<String, Object?>>(
        future: _page,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Text(
              'Historique indisponible. Vos lectures restent accessibles.',
            );
          }
          if (!snapshot.hasData ||
              snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final rows = snapshot.data!['items'] as List;
          return Column(
            children: [
              if (_error != null) Text(_error!),
              Expanded(
                child: ListView(
                  children: [
                    if (rows.isEmpty)
                      const Text('Aucune modification synchronisée.'),
                    for (final raw in rows)
                      Builder(
                        builder: (context) {
                          final row = raw as Map;
                          final candidate = Map<String, Object?>.from(
                            row['candidate'] as Map,
                          );
                          final date = DateTime.tryParse(
                            row['modified_at'] as String,
                          )?.toLocal().toString();
                          final time = date == null
                              ? 'Date inconnue'
                              : date.substring(0, 16);
                          return ListTile(
                            title: Text(
                              candidate.isEmpty
                                  ? 'Suppression ou restauration'
                                  : _describe(candidate),
                            ),
                            subtitle: Text(
                              '$time · ${row['status'] == 'APPLIED' ? 'Appliquée' : 'Valeur non retenue'}',
                            ),
                            trailing: candidate.isEmpty
                                ? null
                                : TextButton(
                                    onPressed: _saving
                                        ? null
                                        : () async {
                                            setState(() {
                                              _saving = true;
                                              _error = null;
                                            });
                                            try {
                                              await widget.onReuse(candidate);
                                              if (context.mounted) {
                                                Navigator.pop(context);
                                              }
                                            } catch (_) {
                                              if (mounted) {
                                                setState(
                                                  () => _error = 'La fiche a changé. Rouvrez-la avant de reprendre une valeur.',
                                                );
                                              }
                                            } finally {
                                              if (mounted) {
                                                setState(() => _saving = false);
                                              }
                                            }
                                          },
                                    child: const Text('Réutiliser'),
                                  ),
                          );
                        },
                      ),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: _saving || _pages.length == 1
                        ? null
                        : () => setState(() {
                            _pages.removeLast();
                            _page = _load();
                          }),
                    child: const Text('Plus récent'),
                  ),
                  Text('Page ${_pages.length}'),
                  TextButton(
                    onPressed: _saving || snapshot.data!['next_before'] == null
                        ? null
                        : () => setState(() {
                            _pages.add(snapshot.data!['next_before'] as String);
                            _page = _load();
                          }),
                    child: const Text('Plus ancien'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Fermer'),
      ),
    ],
  );
}
