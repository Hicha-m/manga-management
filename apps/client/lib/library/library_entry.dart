import 'dart:convert';

import 'entry_details.dart';

enum WorkType {
  manga('MANGA', 'Manga'),
  manhwa('MANHWA', 'Manhwa'),
  manhua('MANHUA', 'Manhua'),
  other('OTHER', 'Autre');

  const WorkType(this.code, this.label);
  final String code;
  final String label;
}

enum ReadingStatus {
  planned('PLANNED', 'À lire'),
  reading('READING', 'En cours'),
  paused('PAUSED', 'En pause'),
  completed('COMPLETED', 'Terminé'),
  dropped('DROPPED', 'Abandonné');

  const ReadingStatus(this.code, this.label);
  final String code;
  final String label;
}

/// Exact thousandths: no binary floating-point chapter arithmetic.
class Chapter {
  const Chapter._(this.milli);
  final int milli;
  static const maxMilli = 999999999999;

  static Chapter? parse(String input) {
    final value = input.trim().replaceAll(',', '.');
    if (value.isEmpty) return null;
    if (!RegExp(r'^\d{1,9}(\.\d{1,3})?$').hasMatch(value)) {
      throw const FormatException(
        'Chapitre positif, avec 3 décimales maximum.',
      );
    }
    final parts = value.split('.');
    return fromMilli(
      int.parse(parts[0]) * 1000 +
          (parts.length == 1 ? 0 : int.parse(parts[1].padRight(3, '0'))),
    );
  }

  static Chapter fromMilli(int value) {
    if (value < 0 || value > maxMilli) {
      throw const FormatException('Chapitre hors limites.');
    }
    return Chapter._(value);
  }

  @override
  String toString() {
    final fraction = (milli % 1000)
        .toString()
        .padLeft(3, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    return '${milli ~/ 1000}${fraction.isEmpty ? '' : '.$fraction'}';
  }
}

class EntryDraft {
  EntryDraft({
    required String title,
    required this.type,
    required this.status,
    required this.progress,
  }) : title = title.trim() {
    if (this.title.isEmpty || this.title.length > 300) {
      throw const FormatException(
        'Le titre doit contenir entre 1 et 300 caractères.',
      );
    }
  }
  final String title;
  final WorkType type;
  final ReadingStatus status;
  final Chapter? progress;
}

class LibraryEntry {
  const LibraryEntry({
    required this.id,
    required this.position,
    required this.title,
    required this.type,
    required this.status,
    required this.progress,
    required this.localRevision,
    this.details,
  });
  final EntryDetails? details;
  final String id;
  final int position;
  final String title;
  final WorkType type;
  final ReadingStatus status;
  final Chapter? progress;
  final int localRevision;

  LibraryEntry withDetails(EntryDetails? details) => LibraryEntry(
    id: id,
    position: position,
    title: title,
    type: type,
    status: status,
    progress: progress,
    localRevision: localRevision,
    details: details,
  );

  /// Nombre total de chapitres, s'il est connu et cohérent avec la lecture.
  int? get _total {
    final total = details?.chapters;
    return total == null || total <= 0 || total * 1000 < (progress?.milli ?? 0)
        ? null
        : total;
  }

  double? get completion {
    final total = _total;
    return total == null ? null : (progress?.milli ?? 0) / (total * 1000);
  }

  String get progressLabel => progress == null
      ? 'Chapitre non renseigné'
      : 'Chapitre $progress${_total == null ? '' : ' / $_total'}';

  EntryDraft draft({Chapter? progress}) => EntryDraft(
    title: title,
    type: type,
    status: status,
    progress: progress ?? this.progress,
  );

  factory LibraryEntry.fromMap(Map<String, Object?> row) => LibraryEntry(
    id: row['id'] as String,
    position: row['position'] as int,
    title: row['title'] as String,
    type: WorkType.values.firstWhere((v) => v.code == row['type']),
    status: ReadingStatus.values.firstWhere((v) => v.code == row['status']),
    progress: row['progress_milli'] == null
        ? null
        : Chapter.fromMilli(row['progress_milli'] as int),
    localRevision: row['local_revision'] as int,
    details: row['details_json'] == null
        ? null
        : EntryDetails.fromJson(
            Map<String, Object?>.from(
              jsonDecode(row['details_json'] as String) as Map,
            ),
          ),
  );
}

class LibraryPageData {
  const LibraryPageData(this.entries, this.hasMore, this.total);
  final List<LibraryEntry> entries;
  final bool hasMore;
  final int total;
}
