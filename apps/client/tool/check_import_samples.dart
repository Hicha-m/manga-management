// Read-only local inspection; never writes file contents or titles to output.
import 'dart:io';

import 'package:manga_management/imports/import_parser.dart';

Future<void> main(List<String> args) async {
  if (args.length != 1) {
    throw ArgumentError('Provide a directory of private import samples.');
  }
  final files = Directory(args.single).listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    try {
      final doc = await ImportParser.parse(await file.readAsBytes());
      stdout.writeln(
        '${file.uri.pathSegments.last}: ${doc.rows.length} rows; ${doc.rows.where((r) => r.problem != null).length} requiring review; ${doc.format}',
      );
    } on FormatException catch (error) {
      if (file.uri.pathSegments.last.startsWith('animelist_')) {
        stdout.writeln('Anime sample: deliberately refused.');
      } else {
        stderr.writeln('${file.uri.pathSegments.last}: ${error.message}');
        exitCode = 1;
      }
    }
  }
}
