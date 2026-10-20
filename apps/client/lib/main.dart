import 'package:flutter/material.dart';
import 'package:path/path.dart' as paths;
import 'package:path_provider/path_provider.dart';

import 'library/library_page.dart';
import 'library/library_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MangaApp());
}

class MangaApp extends StatefulWidget {
  const MangaApp({super.key});
  @override
  State<MangaApp> createState() => _MangaAppState();
}

class _MangaAppState extends State<MangaApp> {
  late Future<LibraryRepository> _repository = _open();
  Future<LibraryRepository> _open() async {
    final directory = await getApplicationSupportDirectory();
    await directory.create(recursive: true);
    return LibraryRepository.open(paths.join(directory.path, 'library.sqlite'));
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Ma bibliothèque',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff42565b)),
      useMaterial3: true,
    ),
    home: FutureBuilder<LibraryRepository>(
      future: _repository,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return LibraryPage(repository: snapshot.data!);
        }
        return Scaffold(
          body: Center(
            child: snapshot.hasError
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Impossible d’ouvrir la bibliothèque locale.'),
                      const Text('Vos données n’ont pas été effacées.'),
                      TextButton(
                        onPressed: () => setState(() => _repository = _open()),
                        child: const Text('Réessayer'),
                      ),
                    ],
                  )
                : const CircularProgressIndicator(),
          ),
        );
      },
    ),
  );
}
