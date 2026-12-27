import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../library/entry_details.dart';
import '../library/library_entry.dart';

class CatalogError implements Exception {
  const CatalogError(this.message);
  final String message;
  @override
  String toString() => message;
}

class CatalogWork {
  const CatalogWork({
    required this.title,
    required this.otherTitle,
    required this.type,
    required this.year,
    required this.references,
    this.details = const EntryDetails(),
  });
  final EntryDetails details;
  final String title;
  final String? otherTitle;
  final WorkType type;
  final int? year;

  /// Identifiants partagés avec les imports et le tracker, MAL en premier.
  final Map<String, String> references;
}

/// Recherche à la demande dans MangaBaka : rien n'est copié en masse.
class CatalogClient {
  CatalogClient({http.Client? transport})
    : _client = transport ?? http.Client();
  final http.Client _client;

  Future<List<CatalogWork>> search(String text) async {
    final query = text.trim();
    if (query.isEmpty) return const [];
    final http.Response response;
    try {
      response = await _client
          .get(
            Uri.https('api.mangabaka.org', '/v1/series/search', {
              'q': query,
              'limit': '25',
            }),
            headers: const {'accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const CatalogError('Le catalogue ne répond pas.');
    } on http.ClientException {
      throw const CatalogError('Le catalogue est injoignable.');
    }
    if (response.statusCode == 429) {
      throw const CatalogError(
        'Trop de recherches. Réessayez dans dix secondes.',
      );
    }
    Object? data;
    if (response.statusCode == 200) {
      try {
        final body = jsonDecode(utf8.decode(response.bodyBytes));
        data = body is Map ? body['data'] : null;
      } on FormatException {
        data = null;
      }
    }
    if (data is! List) {
      throw const CatalogError('Le catalogue est momentanément indisponible.');
    }
    return data.whereType<Map>().map(_work).nonNulls.toList();
  }

  static CatalogWork? _work(Map item) {
    final title = (item['title'] as String? ?? '').trim();
    if (title.isEmpty || (item['state'] ?? 'active') != 'active') return null;
    String? sourceId(String name) {
      final source = (item['source'] as Map?)?[name];
      final id = source is Map ? source['id'] : null;
      return id == null ? null : '$id';
    }

    final mal = sourceId('my_anime_list');
    final anilist = sourceId('anilist');
    final other = [item['romanized_title'], item['native_title']]
        .whereType<String>()
        .where((value) => value.trim().isNotEmpty && value != title)
        .firstOrNull;
    return CatalogWork(
      title: title.length > 300 ? title.substring(0, 300) : title,
      otherTitle: other,
      type: switch (item['type']) {
        'manga' => WorkType.manga,
        'manhwa' => WorkType.manhwa,
        'manhua' => WorkType.manhua,
        _ => WorkType.other,
      },
      year: item['year'] as int?,
      references: {'mal_manga': ?mal, 'anilist_manga': ?anilist},
      details: EntryDetails(
        cover: _cover(item['cover']),
        description: EntryDetails.plainText(item['description'] as String?),
        genres: (item['genres'] as List? ?? const [])
            .whereType<String>()
            .toList(),
        otherTitles: [?other],
        chapters: int.tryParse('${item['total_chapters'] ?? ''}'),
        year: item['year'] as int?,
        siteUrl: anilist == null ? null : 'https://anilist.co/manga/$anilist',
      ),
    );
  }

  static String? _cover(Object? cover) {
    if (cover is! Map) return null;
    for (final size in ['x350', 'x250', 'raw']) {
      final image = cover[size];
      final url = image is Map ? image['x1'] ?? image['url'] : null;
      if (url is String && url.isNotEmpty) return url;
    }
    return null;
  }

  void close() => _client.close();
}
