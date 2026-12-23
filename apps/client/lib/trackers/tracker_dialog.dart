import 'package:flutter/material.dart';

import 'anilist_client.dart';
import 'tracker_controller.dart';

class TrackerDialog extends StatefulWidget {
  const TrackerDialog({super.key, required this.controller});
  final TrackerController controller;
  @override
  State<TrackerDialog> createState() => _TrackerDialogState();
}

class _TrackerDialogState extends State<TrackerDialog> {
  late final _name = TextEditingController(
    text: widget.controller.account?.userName,
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error is TrackerError
              ? error.message
              : 'Connexion à AniList impossible.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final connected = widget.controller.account != null;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        title: const Text('Suivi AniList'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Les chapitres notés sur AniList (par MAL-Sync, par exemple) '
                'arrivent ici tout seuls. L’app ne modifie jamais AniList.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _name,
                enabled: !_busy,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Pseudo AniList',
                  helperText: 'Votre profil AniList doit être public.',
                  errorText: _error,
                  errorMaxLines: 3,
                ),
                onSubmitted: (_) =>
                    _run(() => widget.controller.connect(_name.text)),
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: LinearProgressIndicator(),
                ),
            ],
          ),
        ),
        actions: [
          if (connected)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _run(widget.controller.disconnect),
              child: const Text('Arrêter le suivi'),
            ),
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: _busy
                ? null
                : () => _run(() => widget.controller.connect(_name.text)),
            child: const Text('Suivre'),
          ),
        ],
      ),
    );
  }
}
