import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../library/library_repository.dart';
import 'api_connection.dart';

class SyncController extends ChangeNotifier {
  SyncController(this.repository, this.api);
  final LibraryRepository repository;
  final ApiConnection api;
  Future<void>? _running;
  DateTime? _retryAt;
  int _failures = 0;
  bool _closed = false;
  String message = 'Synchronisation en attente.';
  int pending = 0;
  int rejected = 0;
  bool get busy => _running != null;
  void _update(String value) {
    message = value;
    if (!_closed) notifyListeners();
  }

  Future<void> synchronize() {
    if (_closed) return Future.value();
    if (_running != null) return _running!;
    if (_retryAt != null && DateTime.now().isBefore(_retryAt!)) {
      return Future.value();
    }
    final task = _cycle();
    _running = task;
    _update('Synchronisation…');
    return task.whenComplete(() {
      _running = null;
      if (!_closed) notifyListeners();
    });
  }

  Future<void> _cycle() async {
    try {
      final session = api.session;
      if (session == null) {
        throw const ApiError(
          'AUTH_REQUIRED',
          'Reconnectez-vous pour synchroniser.',
          status: 401,
        );
      }
      await repository.bindAccount(session.userId, session.baseUrl);
      if (await repository.syncCursor() == null) {
        var state = await repository.snapshotProgress();
        if (state['snapshot_id'] == null) {
          final snapshot = await api.request('sync/snapshots', method: 'POST');
          await repository.startSnapshot(
            snapshot['snapshot_id'] as String,
            snapshot['cursor'] as String,
          );
          state = await repository.snapshotProgress();
        }
        var after = state['next_after'] as String?;
        do {
          final page = await api.request(
            'sync/snapshots/${state['snapshot_id']}/pages${after == null ? '' : '?after=${Uri.encodeComponent(after)}'}',
          );
          after = page['next_after'] as String?;
          await repository.applySnapshot(
            page['items'] as List,
            nextAfter: after,
            complete: after == null,
          );
        } while (after != null && !_closed);
        if (_closed) return;
      }
      // Bounded cycle: larger imports continue on the next scheduled attempt.
      for (var batch = 0; batch < 20 && !_closed; batch++) {
        final operations = await repository.pendingOperations();
        if (operations.isEmpty) break;
        final reply = await api.request(
          'sync/push',
          method: 'POST',
          body: {
            'schema_version': 1,
            'device_id': session.deviceId,
            'operations': operations,
          },
        );
        final results = reply['results'] as List;
        await repository.acknowledge(results);
        if (results.any((r) => (r as Map)['status'] == 'RETRY_LATER')) {
          throw const ApiError(
            'RETRY_LATER',
            'Une opération doit être retransmise ; vos saisies sont conservées.',
          );
        }
      }
      var hasMore = true;
      while (hasMore && !_closed) {
        final cursor = await repository.syncCursor();
        final page = await api.request(
          'sync/pull?cursor=${Uri.encodeComponent(cursor!)}',
        );
        await repository.applyFeed(
          page['events'] as List,
          page['next_cursor'] as String,
        );
        hasMore = page['has_more'] as bool;
      }
      final counts = await repository.syncCounts();
      pending = counts.pending;
      rejected = counts.rejected;
      _failures = 0;
      _retryAt = null;
      _update(
        rejected > 0
            ? '$rejected modification(s) refusée(s), conservée(s) sur cet appareil.'
            : pending > 0
            ? '$pending modification(s) en attente.'
            : 'Bibliothèque synchronisée.',
      );
    } on ApiError catch (error) {
      if (error.code == 'CURSOR_EXPIRED' || error.code == 'SNAPSHOT_EXPIRED') {
        // Existing outbox and local library survive the bootstrap reset.
        await repository.resetSyncCursor();
      }
      _schedule(error.retryAfter);
      _update(
        error.status == 401
            ? 'Session expirée : reconnectez-vous. Lectures conservées.'
            : error.message,
      );
    } catch (_) {
      _schedule(null);
      _update(
        'Serveur indisponible. Vos modifications restent sur cet appareil.',
      );
    }
  }

  void _schedule(int? retryAfter) {
    _failures++;
    final delay =
        retryAfter ?? min(300, 2 << min(_failures, 7)) + Random().nextInt(3);
    _retryAt = DateTime.now().add(Duration(seconds: delay));
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
