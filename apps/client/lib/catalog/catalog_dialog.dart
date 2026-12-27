import 'package:flutter/material.dart';

import '../library/cover_cache.dart';
import 'catalog_client.dart';

/// Renvoie l'œuvre choisie, ou null.
class CatalogDialog extends StatefulWidget {
  const CatalogDialog({
    super.key,
    required this.client,
    this.covers,
    this.initial = '',
  });
  final CoverCache? covers;
  final CatalogClient client;
  final String initial;
  @override
  State<CatalogDialog> createState() => _CatalogDialogState();
}

class _CatalogDialogState extends State<CatalogDialog> {
  late final _query = TextEditingController(text: widget.initial);
  List<CatalogWork>? _works;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.initial.trim().isNotEmpty) _search();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_busy || _query.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final works = await widget.client.search(_query.text);
      if (mounted) setState(() => _works = works);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is CatalogError
              ? error.message
              : 'Recherche impossible.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Chercher dans le catalogue'),
    content: SizedBox(
      width: 520,
      height: 460,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _query,
            autofocus: true,
            maxLength: 300,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: 'Titre',
              errorText: _error,
              suffixIcon: IconButton(
                tooltip: 'Chercher',
                onPressed: _busy ? null : _search,
                icon: const Icon(Icons.search),
              ),
            ),
            onSubmitted: (_) => _search(),
          ),
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: _works == null
                ? const SizedBox()
                : _works!.isEmpty
                ? const Center(child: Text('Aucun titre trouvé.'))
                : ListView.builder(
                    itemCount: _works!.length,
                    itemBuilder: (context, index) {
                      final work = _works![index];
                      return ListTile(
                        leading: SizedBox(
                          width: 40,
                          height: 56,
                          child: Cover(
                            url: work.details.cover,
                            cache: widget.covers,
                          ),
                        ),
                        title: Text(work.title),
                        subtitle: Text(
                          [
                            work.type.label,
                            if (work.year != null) '${work.year}',
                            ?work.otherTitle,
                          ].join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => Navigator.pop(context, work),
                      );
                    },
                  ),
          ),
          Text(
            'Données : MangaBaka (mangabaka.org), CC BY-NC-SA 4.0',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Fermer'),
      ),
    ],
  );
}
