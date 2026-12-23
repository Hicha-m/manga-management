import 'dart:async';

import 'package:flutter/foundation.dart';

import '../library/library_repository.dart';
import 'anilist_client.dart';

/// Récupère la liste AniList à l'ouverture, au retour dans l'app et
/// périodiquement. Les appels rapprochés sont ignorés pour ménager AniList.
class TrackerController extends ChangeNotifier {
  TrackerController(this.repository, this.client, {DateTime Function()? now})
    : _now = now ?? DateTime.now;
  final LibraryRepository repository;
  final AniListClient client;
  final DateTime Function() _now;
  static const interval = Duration(minutes: 2);

  Future<bool>? _running;
  DateTime? _notBefore;
  bool _closed = false;
  TrackerAccount? account;
  String? message;
  bool get busy => _running != null;

  void _notify() {
    if (!_closed) notifyListeners();
  }

  /// Vérifie que la liste est lisible avant d'enregistrer le pseudo.
  Future<TrackerReport> connect(String userName) async {
    final name = userName.trim();
    if (name.isEmpty) throw const TrackerError('Indiquez votre pseudo.');
    final readings = await client.mangaList(name);
    await _running;
    await repository.connectTracker(name);
    final report = await repository.applyTracker(name, readings);
    account = await repository.trackerAccount();
    _notBefore = _now().add(interval);
    message = _describe(report);
    _notify();
    return report;
  }

  Future<void> disconnect() async {
    await repository.disconnectTracker();
    account = null;
    message = null;
    _notify();
  }

  /// Renvoie true si la bibliothèque a changé.
  Future<bool> refresh({bool force = false}) {
    if (_closed) return Future.value(false);
    if (_running != null) return _running!;
    final wait = _notBefore;
    if (!force && wait != null && _now().isBefore(wait)) {
      return Future.value(false);
    }
    final task = _refresh();
    _running = task;
    _notify();
    return task.whenComplete(() {
      _running = null;
      _notify();
    });
  }

  Future<bool> _refresh() async {
    try {
      account = await repository.trackerAccount();
      final current = account;
      if (current == null) return false;
      _notBefore = _now().add(interval);
      final readings = await client.mangaList(current.userName);
      final report = await repository.applyTracker(current.userName, readings);
      account = await repository.trackerAccount();
      message = account == null ? null : _describe(report);
      return report.changed;
    } on TrackerError catch (error) {
      if (error.retryAfter != null) _notBefore = _now().add(error.retryAfter!);
      message = '${error.message} Vos lectures locales sont conservées.';
      return false;
    } catch (_) {
      message = 'Mise à jour AniList impossible. Vos lectures locales sont conservées.';
      return false;
    }
  }

  static String _describe(TrackerReport report) {
    final parts = [
      if (report.created > 0) '${report.created} ajout(s)',
      if (report.updated > 0) '${report.updated} mise(s) à jour',
      if (report.review > 0) '${report.review} en double à vérifier',
    ];
    return parts.isEmpty ? 'AniList à jour' : 'AniList : ${parts.join(', ')}';
  }

  @override
  void dispose() {
    _closed = true;
    client.close();
    super.dispose();
  }
}
