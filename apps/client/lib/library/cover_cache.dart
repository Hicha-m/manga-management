import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as paths;

/// Garde les couvertures sur l'appareil, pour les voir aussi hors ligne.
class CoverCache {
  CoverCache(this.directory, {http.Client? transport})
    : _client = transport ?? http.Client();
  final String directory;
  final http.Client _client;
  final _pending = <String, Future<File?>>{};
  static const _maxBytes = 5 * 1024 * 1024;

  Future<File?> get(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return Future.value();
    return _pending[url] ??= _load(uri).then((file) {
      // Un échec sera retenté au prochain affichage.
      if (file == null) _pending.remove(url);
      return file;
    });
  }

  Future<File?> _load(Uri uri) async {
    try {
      final name = sha256.convert('$uri'.codeUnits).toString();
      final file = File(paths.join(directory, name));
      if (await file.exists()) return file;
      final response = await _client
          .get(uri)
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200 ||
          response.bodyBytes.isEmpty ||
          response.bodyBytes.length > _maxBytes) {
        return null;
      }
      await file.parent.create(recursive: true);
      // Renommage atomique : une coupure ne laisse pas d'image tronquée.
      final part = File('${file.path}.part');
      await part.writeAsBytes(response.bodyBytes, flush: true);
      return await part.rename(file.path);
    } catch (_) {
      return null;
    }
  }

  void close() => _client.close();
}

class Cover extends StatefulWidget {
  const Cover({super.key, required this.url, required this.cache});
  final String? url;
  final CoverCache? cache;
  @override
  State<Cover> createState() => _CoverState();
}

class _CoverState extends State<Cover> {
  Future<File?>? _file;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant Cover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _load();
  }

  void _load() {
    final url = widget.url;
    _file = url == null ? null : widget.cache?.get(url);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: colors.surfaceContainerHigh,
      child: Center(
        child: Icon(Icons.auto_stories_outlined, color: colors.outline),
      ),
    );
    return FutureBuilder<File?>(
      future: _file,
      builder: (context, snapshot) {
        final file = snapshot.data;
        return file == null
            ? placeholder
            : Image.file(
                file,
                fit: BoxFit.cover,
                cacheWidth: 460,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => placeholder,
              );
      },
    );
  }
}
