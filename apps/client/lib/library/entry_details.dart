/// Informations publiques d'une œuvre, remplacées à chaque lecture du tracker.
/// Elles ne font partie ni des saisies personnelles ni de la synchronisation.
class EntryDetails {
  const EntryDetails({
    this.cover,
    this.description,
    this.genres = const [],
    this.otherTitles = const [],
    this.chapters,
    this.publication,
    this.year,
    this.averageScore,
    this.myScore,
    this.siteUrl,
  });
  final String? cover, description, siteUrl;
  final List<String> genres, otherTitles;
  final int? chapters, year, averageScore;
  final double? myScore;

  /// Libellé français de l'état de parution.
  final String? publication;

  Map<String, Object?> toJson() => {
    'cover': ?cover,
    'description': ?description,
    if (genres.isNotEmpty) 'genres': genres,
    if (otherTitles.isNotEmpty) 'other_titles': otherTitles,
    'chapters': ?chapters,
    'publication': ?publication,
    'year': ?year,
    'average_score': ?averageScore,
    'my_score': ?myScore,
    'site_url': ?siteUrl,
  };

  factory EntryDetails.fromJson(Map<String, Object?> json) => EntryDetails(
    cover: json['cover'] as String?,
    description: json['description'] as String?,
    genres: List<String>.from(json['genres'] as List? ?? const []),
    otherTitles: List<String>.from(json['other_titles'] as List? ?? const []),
    chapters: json['chapters'] as int?,
    publication: json['publication'] as String?,
    year: json['year'] as int?,
    averageScore: json['average_score'] as int?,
    myScore: (json['my_score'] as num?)?.toDouble(),
    siteUrl: json['site_url'] as String?,
  );

  static String? plainText(String? html) {
    if (html == null) return null;
    final text = html
        .replaceAll(RegExp(r'\s*\n\s*'), ' ')
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&quot;', '"')
        .replaceAll('&#039;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll(RegExp(r' *\n *'), '\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
    return text.isEmpty ? null : text;
  }
}
