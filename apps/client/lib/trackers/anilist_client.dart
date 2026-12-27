import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../library/entry_details.dart';
import '../library/library_entry.dart';

/// Erreur affichable telle quelle à l'utilisateur.
class TrackerError implements Exception {
  const TrackerError(this.message, {this.retryAfter});
  final String message;
  final Duration? retryAfter;
  @override
  String toString() => message;
}

/// État d'une lecture tel qu'il est publié par le tracker.
class RemoteReading {
  const RemoteReading({
    required this.mediaId,
    required this.malId,
    required this.title,
    required this.type,
    required this.status,
    required this.progress,
    required this.updatedAt,
    this.details = const EntryDetails(),
  });
  final EntryDetails details;
  final int mediaId;
  final int? malId;
  final String title;
  final WorkType type;
  final ReadingStatus status;
  final int progress;

  /// Absente pour les anciennes entrées importées dans AniList.
  final DateTime? updatedAt;
}

/// Lecture seule d'une liste AniList publique : aucun jeton n'est nécessaire.
class AniListClient {
  AniListClient({http.Client? transport})
    : _client = transport ?? http.Client();
  final http.Client _client;
  static final _endpoint = Uri.parse('https://graphql.anilist.co');
  static const _perChunk = 500;
  static const _maxChunks = 40;
  static const _query = r'''
query ($name: String, $chunk: Int, $perChunk: Int) {
  MediaListCollection(userName: $name, type: MANGA, chunk: $chunk, perChunk: $perChunk) {
    hasNextChunk
    lists {
      entries {
        status
        progress
        updatedAt
        score(format: POINT_10_DECIMAL)
        media {
          id
          idMal
          format
          countryOfOrigin
          title { english romaji native }
          synonyms
          coverImage { large }
          description(asHtml: false)
          genres
          chapters
          status
          averageScore
          siteUrl
          startDate { year }
        }
      }
    }
  }
}''';

  Future<List<RemoteReading>> mangaList(String userName) async {
    // Une œuvre peut figurer dans plusieurs listes personnalisées.
    final readings = <int, RemoteReading>{};
    for (var chunk = 1; chunk <= _maxChunks; chunk++) {
      final data = await _send({
        'name': userName,
        'chunk': chunk,
        'perChunk': _perChunk,
      });
      final collection = data['MediaListCollection'];
      if (collection is! Map) {
        throw const TrackerError('Réponse AniList inattendue.');
      }
      for (final list in collection['lists'] as List? ?? const []) {
        for (final entry in (list as Map)['entries'] as List? ?? const []) {
          final reading = _reading(entry as Map);
          if (reading != null) readings[reading.mediaId] = reading;
        }
      }
      if (collection['hasNextChunk'] != true) return readings.values.toList();
    }
    throw const TrackerError('Liste AniList trop grande.');
  }

  static RemoteReading? _reading(Map entry) {
    final media = entry['media'];
    final status = _statuses[entry['status']];
    if (media is! Map || media['id'] is! int || status == null) return null;
    final titles = media['title'] as Map? ?? const {};
    final names = {
      for (final name in [
        titles['english'],
        titles['romaji'],
        titles['native'],
        ...media['synonyms'] as List? ?? const [],
      ])
        if (name is String && name.trim().isNotEmpty) name.trim(),
    };
    if (names.isEmpty) return null;
    final title = names.first;
    final score = (entry['score'] as num? ?? 0).toDouble();
    final seconds = entry['updatedAt'] as int? ?? 0;
    return RemoteReading(
      mediaId: media['id'] as int,
      malId: media['idMal'] as int?,
      title: title.length > 300 ? title.substring(0, 300) : title,
      type: media['format'] == 'NOVEL'
          ? WorkType.other
          : switch (media['countryOfOrigin']) {
              'JP' => WorkType.manga,
              'KR' => WorkType.manhwa,
              'CN' || 'TW' => WorkType.manhua,
              _ => WorkType.other,
            },
      status: status,
      progress: entry['progress'] as int? ?? 0,
      updatedAt: seconds <= 0
          ? null
          : DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true),
      details: EntryDetails(
        cover: (media['coverImage'] as Map?)?['large'] as String?,
        description: EntryDetails.plainText(media['description'] as String?),
        genres: (media['genres'] as List? ?? const [])
            .whereType<String>()
            .toList(),
        otherTitles: names.skip(1).toList(),
        chapters: media['chapters'] as int?,
        publication: switch (media['status']) {
          'RELEASING' => 'En parution',
          'FINISHED' => 'Parution terminée',
          'HIATUS' => 'Parution en pause',
          'CANCELLED' => 'Parution arrêtée',
          'NOT_YET_RELEASED' => 'À paraître',
          _ => null,
        },
        year: (media['startDate'] as Map?)?['year'] as int?,
        averageScore: media['averageScore'] as int?,
        myScore: score > 0 ? score : null,
        siteUrl: media['siteUrl'] as String?,
      ),
    );
  }

  static const _statuses = {
    'CURRENT': ReadingStatus.reading,
    'REPEATING': ReadingStatus.reading,
    'PLANNING': ReadingStatus.planned,
    'PAUSED': ReadingStatus.paused,
    'COMPLETED': ReadingStatus.completed,
    'DROPPED': ReadingStatus.dropped,
  };

  Future<Map> _send(Map<String, Object?> variables) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            _endpoint,
            headers: const {
              'content-type': 'application/json',
              'accept': 'application/json',
            },
            body: jsonEncode({'query': _query, 'variables': variables}),
          )
          .timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw const TrackerError('AniList ne répond pas.');
    } on http.ClientException {
      throw const TrackerError('AniList est injoignable.');
    }
    if (response.statusCode == 429) {
      throw TrackerError(
        'AniList demande de patienter.',
        retryAfter: Duration(
          seconds: int.tryParse(response.headers['retry-after'] ?? '') ?? 60,
        ),
      );
    }
    Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      body = null;
    }
    final errors = body is Map ? body['errors'] : null;
    if (errors is List && errors.isNotEmpty) {
      final message = '${(errors.first as Map)['message'] ?? ''}'.toLowerCase();
      if (message.contains('private')) {
        throw const TrackerError(
          'Ce profil AniList est privé. Rendez-le public dans les réglages AniList.',
        );
      }
      if (response.statusCode == 404 || message.contains('not found')) {
        throw const TrackerError('Pseudo AniList introuvable.');
      }
      throw const TrackerError('AniList a refusé la demande.');
    }
    final data = body is Map ? body['data'] : null;
    if (response.statusCode != 200 || data is! Map) {
      throw const TrackerError('AniList est momentanément indisponible.');
    }
    return data;
  }

  void close() => _client.close();
}
