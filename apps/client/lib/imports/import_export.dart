import 'package:csv/csv.dart';

import '../library/library_repository.dart';

Future<String> exportLibraryCsv(LibraryRepository repository) async {
  final rows = <List<Object?>>[
    [
      'manga_export_version',
      'entry_id',
      'title',
      'work_type',
      'reading_status',
      'chapter',
      'formula_escaped',
    ],
  ];
  int? before;
  do {
    final page = await repository.page(before: before, limit: 100);
    for (final entry in page.entries) {
      final escaped = RegExp(r'^[=+@\-\t\r\n]').hasMatch(entry.title);
      rows.add([
        '1',
        entry.id,
        escaped ? "'${entry.title}" : entry.title,
        entry.type.code,
        entry.status.code,
        entry.progress?.toString() ?? '',
        escaped ? '1' : '0',
      ]);
    }
    if (rows.length > 20001) {
      throw const FormatException('Export limité à 20 000 entrées.');
    }
    if (!page.hasMore) break;
    before = page.entries.last.position;
  } while (true);
  return Csv(
    fieldDelimiter: ';',
    lineDelimiter: '\r\n',
    addBom: true,
    autoDetect: false,
  ).encode(rows);
}
