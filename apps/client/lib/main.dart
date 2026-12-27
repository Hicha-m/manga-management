import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as paths;
import 'package:path_provider/path_provider.dart';

import 'catalog/catalog_client.dart';
import 'library/cover_cache.dart';
import 'library/library_entry.dart';
import 'library/library_page.dart';
import 'library/library_repository.dart';
import 'sync/account_dialog.dart';
import 'sync/api_connection.dart';
import 'sync/history_dialog.dart';
import 'sync/sync_controller.dart';
import 'trackers/anilist_client.dart';
import 'trackers/tracker_controller.dart';
import 'trackers/tracker_dialog.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MangaApp());
}

class _Workspace {
  _Workspace(this.repository, this.directory, {this.api})
    : sync = api == null ? null : SyncController(repository, api),
      tracker = TrackerController(repository, AniListClient());
  final LibraryRepository repository;
  final String directory;
  final ApiConnection? api;
  final SyncController? sync;
  late final covers = CoverCache(paths.join(directory, 'covers'));
  final TrackerController tracker;
  void close() {
    tracker.dispose();
    covers.close();
    sync?.dispose();
    api?.close();
  }
}

class MangaApp extends StatefulWidget {
  const MangaApp({super.key});
  @override
  State<MangaApp> createState() => _MangaAppState();
}

class _MangaAppState extends State<MangaApp> with WidgetsBindingObserver {
  final SessionVault _vault = const PlatformSessionVault();
  late Future<_Workspace> _workspace = _open();
  _Workspace? _current;
  Timer? _timer;
  String? _notice;
  int _dataVersion = 0;
  final _catalog = CatalogClient();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    }
  }

  void _refresh({bool force = false}) {
    final workspace = _current;
    if (workspace == null) return;
    unawaited(workspace.sync?.synchronize() ?? Future.value());
    unawaited(_track(workspace, force: force));
  }

  Future<void> _track(_Workspace workspace, {bool force = false}) async {
    if (await workspace.tracker.refresh(force: force)) _trackerChanged();
  }

  void _trackerChanged() {
    if (!mounted) return;
    setState(() => _dataVersion++);
    unawaited(_current?.sync?.synchronize() ?? Future.value());
  }

  Future<void> _openTracker(BuildContext context, _Workspace workspace) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => TrackerDialog(controller: workspace.tracker),
    );
    if (changed == true) _trackerChanged();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  _Workspace _watch(_Workspace workspace) {
    _current?.sync?.removeListener(_changed);
    _current?.tracker.removeListener(_changed);
    _current?.close();
    _current = workspace;
    workspace.sync?.addListener(_changed);
    workspace.tracker.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(_current, workspace)) {
        _refresh();
      }
    });
    return workspace;
  }

  Future<_Workspace> _account(String directory, ApiConnection api) async {
    final session = api.session!;
    final key = sha256
        .convert(utf8.encode('${session.baseUrl}|${session.userId}'))
        .toString();
    final repository = await LibraryRepository.open(
      paths.join(directory, 'account-$key.sqlite'),
      deviceId: session.deviceId,
    );
    await repository.bindAccount(session.userId, session.baseUrl);
    return _Workspace(repository, directory, api: api);
  }

  Future<_Workspace> _open() async {
    final directory = await getApplicationSupportDirectory();
    await directory.create(recursive: true);
    final guest = await LibraryRepository.open(
      paths.join(directory.path, 'library.sqlite'),
    );
    // Sous Linux, un trousseau verrouillé bloque tout l'affichage. On ne
    // l'interroge que si un compte a déjà servi ici, une fois la fenêtre visible.
    final hasAccount = await directory.list().any(
      (file) => paths.basename(file.path).startsWith('account-'),
    );
    if (!hasAccount) return _watch(_Workspace(guest, directory.path));
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    try {
      final stored = await _vault.read();
      if (stored != null) {
        final session = AccountSession.fromJson(
          Map<String, Object?>.from(jsonDecode(stored) as Map),
        );
        return _watch(
          await _account(
            directory.path,
            ApiConnection(session.baseUrl, vault: _vault, session: session),
          ),
        );
      }
    } catch (_) {
      _notice = 'Connexion au compte à rétablir. La bibliothèque locale reste disponible.';
    }
    return _watch(_Workspace(guest, directory.path));
  }

  Future<void> _connect(BuildContext context, _Workspace current) async {
    final guest = await LibraryRepository.open(
      paths.join(current.directory, 'library.sqlite'),
    );
    final device = await guest.installationId();
    if (!context.mounted) return;
    final api = await showAccountDialog(context, device, _vault);
    if (api == null || !context.mounted) return;
    final next = await _account(current.directory, api);
    final counts = await next.repository.syncCounts();
    if ((await next.repository.page()).total == 0 &&
        counts.pending == 0 &&
        (await guest.page()).total > 0 &&
        context.mounted) {
      final copy = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Copier vos lectures locales ?'),
          content: const Text(
            'Une copie sera ajoutée à ce compte. Les titres ne seront pas fusionnés automatiquement. La bibliothèque locale d’origine est conservée.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Garder séparées'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Copier'),
            ),
          ],
        ),
      );
      if (copy == true) await next.repository.copyGuest(guest.path);
    }
    if (mounted) {
      setState(() {
        _notice = null;
        _workspace = Future.value(_watch(next));
      });
    }
  }

  Future<void> _logout(_Workspace current) async {
    if (current.sync?.busy == true) return;
    setState(() {
      _workspace = (() async {
        await current.api?.logout();
        _notice = null;
        return _open();
      })();
    });
  }

  Future<void> _history(
    BuildContext context,
    _Workspace workspace,
    LibraryEntry entry,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (context) => HistoryDialog(
        api: workspace.api!,
        entryId: entry.id,
        onReuse: (candidate) async {
          await workspace.repository.save(
            EntryDraft(
              title: candidate['title'] as String? ?? entry.title,
              type: candidate['type'] == null
                  ? entry.type
                  : WorkType.values.firstWhere(
                      (v) => v.code == candidate['type'],
                    ),
              status: candidate['status'] == null
                  ? entry.status
                  : ReadingStatus.values.firstWhere(
                      (v) => v.code == candidate['status'],
                    ),
              progress: candidate.containsKey('progress')
                  ? Chapter.parse(candidate['progress'] as String? ?? '')
                  : entry.progress,
            ),
            original: entry,
          );
          unawaited(workspace.sync!.synchronize());
        },
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _current?.sync?.removeListener(_changed);
    _current?.tracker.removeListener(_changed);
    _current?.close();
    _catalog.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Ma bibliothèque',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff4fa3b8),
        brightness: Brightness.dark,
        surface: Colors.black,
      ),
      useMaterial3: true,
    ),
    home: FutureBuilder<_Workspace>(
      future: _workspace,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.hasData) {
          final workspace = snapshot.data!;
          return LibraryPage(
            key: ValueKey(workspace.repository.path),
            repository: workspace.repository,
            accountConnected: workspace.api != null,
            syncMessage: workspace.sync?.message ?? _notice,
            syncBusy: workspace.sync?.busy ?? false,
            covers: workspace.covers,
            // Aucun serveur n'est en ligne : le compte reste réservé au
            // développement.
            onConnect: kDebugMode ? () => _connect(context, workspace) : null,
            onLogout: () => _logout(workspace),
            catalog: _catalog,
            dataVersion: _dataVersion,
            trackerConnected: workspace.tracker.account != null,
            trackerMessage: workspace.tracker.message,
            onTracker: () => _openTracker(context, workspace),
            onSync: workspace.sync == null && workspace.tracker.account == null
                ? null
                : () => _refresh(force: true),
            onChanged: workspace.sync == null
                ? null
                : () => unawaited(workspace.sync!.synchronize()),
            onHistory: workspace.api == null
                ? null
                : (entry) => _history(context, workspace, entry),
          );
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
                        onPressed: () => setState(() => _workspace = _open()),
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
