import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiError implements Exception {
  const ApiError(this.code, this.message, {this.status = 0, this.retryAfter});
  final String code;
  final String message;
  final int status;
  final int? retryAfter;
  @override
  String toString() => message;
}

abstract interface class SessionVault {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}

class PlatformSessionVault implements SessionVault {
  const PlatformSessionVault();
  static const _storage = FlutterSecureStorage();
  static const _key = 'manga.session.v1';
  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
  @override
  Future<void> clear() => _storage.delete(key: _key);
}

class AccountSession {
  const AccountSession({
    required this.baseUrl,
    required this.userId,
    required this.deviceId,
    required this.accessToken,
    required this.refreshToken,
  });
  final String baseUrl, userId, deviceId, accessToken, refreshToken;
  factory AccountSession.fromJson(Map<String, Object?> value) => AccountSession(
    baseUrl: value['base_url'] as String,
    userId: value['user_id'] as String,
    deviceId: value['device_id'] as String,
    accessToken: value['access_token'] as String,
    refreshToken: value['refresh_token'] as String,
  );
  Map<String, Object?> toJson() => {
    'base_url': baseUrl,
    'user_id': userId,
    'device_id': deviceId,
    'access_token': accessToken,
    'refresh_token': refreshToken,
  };
}

class ApiConnection {
  factory ApiConnection(
    String url, {
    required SessionVault vault,
    http.Client? transport,
    AccountSession? session,
    bool? allowLocalHttp,
  }) {
    final allow = allowLocalHttp ?? kDebugMode;
    final base = validateBase(url, allowLocalHttp: allow);
    if (session != null &&
        validateBase(session.baseUrl, allowLocalHttp: allow) != base) {
      throw const FormatException('La session appartient à un autre serveur.');
    }
    return ApiConnection._(base, vault, transport ?? http.Client(), session);
  }
  ApiConnection._(this.base, this.vault, this._client, this._session);
  final Uri base;
  final SessionVault vault;
  final http.Client _client;
  AccountSession? _session;
  Future<void>? _refreshing;
  int _epoch = 0;
  Future<void> _vaultQueue = Future.value();
  Future<void> _persist(AccountSession next, int epoch) {
    final task = _vaultQueue.then((_) async {
      if (epoch != _epoch) {
        throw const ApiError('AUTH_REQUIRED', 'Session fermée.', status: 401);
      }
      await vault.write(jsonEncode(next.toJson()));
      if (epoch == _epoch) _session = next;
    });
    _vaultQueue = task.catchError((Object _) {});
    return task;
  }

  AccountSession? get session => _session;

  static Uri validateBase(String url, {required bool allowLocalHttp}) {
    final uri = Uri.parse(url.trim());
    final local = [
      'localhost',
      '127.0.0.1',
      '::1',
      '10.0.2.2',
    ].contains(uri.host);
    if (!uri.hasAuthority ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path != '' && uri.path != '/') ||
        (uri.scheme != 'https' &&
            !(allowLocalHttp && uri.scheme == 'http' && local))) {
      throw const FormatException(
        'Adresse HTTPS du serveur requise (HTTP local uniquement en développement).',
      );
    }
    return uri.replace(path: '');
  }

  Future<Map<String, Object?>> _send(
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
    String? token,
  }) async {
    final request = http.Request(method, base.resolve('/v1/$path'))
      ..followRedirects = false;
    request.headers['accept'] = 'application/json';
    if (token != null) request.headers['authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final response = await _client
        .send(request)
        .timeout(const Duration(seconds: 20));
    final bytes = <int>[];
    await for (final chunk in response.stream.timeout(
      const Duration(seconds: 20),
    )) {
      bytes.addAll(chunk);
      if (bytes.length > 2 * 1024 * 1024) {
        throw const ApiError(
          'RESPONSE_TOO_LARGE',
          'Réponse du serveur trop volumineuse.',
        );
      }
    }
    Map<String, Object?> data = {};
    if (bytes.isNotEmpty) {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map) {
        throw const FormatException('Réponse serveur invalide.');
      }
      data = Map<String, Object?>.from(decoded);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = data['error'] as Map?;
      throw ApiError(
        error?['code'] as String? ?? 'HTTP_ERROR',
        error?['message'] as String? ?? 'Connexion au serveur impossible.',
        status: response.statusCode,
        retryAfter: int.tryParse(response.headers['retry-after'] ?? ''),
      );
    }
    return data;
  }

  Future<Map<String, Object?>> registerPassword({
    required String email,
    required String password,
    required String deviceId,
    required String platform,
  }) => _send(
    'auth/register',
    method: 'POST',
    body: {
      'email': email,
      'password': password,
      'device_id': deviceId,
      'device_name': platform == 'ANDROID' ? 'Téléphone Android' : 'PC Windows',
      'platform': platform,
    },
  );

  Future<void> requestEmailCode(String email, {required bool reset}) async {
    await _send(
      reset ? 'auth/password/reset-request' : 'auth/email/confirmation-request',
      method: 'POST',
      body: {'email': email},
    );
  }

  Future<void> completeEmailCode({
    required String email,
    required String code,
    required String newPassword,
    required bool reset,
  }) async {
    await _send(
      reset ? 'auth/password/reset' : 'auth/email/confirm',
      method: 'POST',
      body: {'email': email, 'code': code, 'new_password': newPassword},
    );
  }

  Future<void> login({
    required String email,
    required String password,
    required String deviceId,
    required String platform,
    bool register = false,
  }) async {
    final epoch = _epoch;
    final body = <String, Object?>{
      'email': email,
      'password': password,
      'device_id': deviceId,
      'device_name': platform == 'ANDROID' ? 'Téléphone Android' : 'PC Windows',
      'platform': platform,
    };
    if (register) {
      final registration = await registerPassword(
        email: email,
        password: password,
        deviceId: deviceId,
        platform: platform,
      );
      if (registration['verification_required'] == true) {
        throw const ApiError(
          'EMAIL_VERIFICATION_REQUIRED',
          'Confirmez votre adresse avant de vous connecter.',
          status: 403,
        );
      }
    }
    final result = await _send('auth/login', method: 'POST', body: body);
    final next = AccountSession.fromJson({
      ...result,
      'base_url': base.toString(),
    });
    if (next.deviceId != deviceId) {
      throw const FormatException('Appareil serveur inattendu.');
    }
    await _persist(next, epoch);
  }

  Future<Map<String, Object?>> request(
    String path, {
    String method = 'GET',
    Map<String, Object?>? body,
  }) async {
    final current = _session;
    if (current == null) {
      throw const ApiError(
        'AUTH_REQUIRED',
        'Reconnectez-vous au compte.',
        status: 401,
      );
    }
    try {
      return await _send(
        path,
        method: method,
        body: body,
        token: current.accessToken,
      );
    } on ApiError catch (error) {
      if (error.status != 401) rethrow;
      // An overlapping request may already have rotated the captured token.
      if (_session?.accessToken == current.accessToken) {
        final pending = _refreshing ??= _refresh();
        try {
          await pending;
        } finally {
          if (identical(_refreshing, pending)) _refreshing = null;
        }
      }
      return _send(
        path,
        method: method,
        body: body,
        token: _session?.accessToken,
      );
    }
  }

  Future<void> _refresh() async {
    final current = _session;
    if (current == null) {
      throw const ApiError(
        'AUTH_REQUIRED',
        'Reconnectez-vous au compte.',
        status: 401,
      );
    }
    final epoch = _epoch;
    final result = await _send(
      'auth/refresh',
      method: 'POST',
      body: {'refresh_token': current.refreshToken},
    );
    final next = AccountSession.fromJson({
      ...result,
      'base_url': base.toString(),
    });
    if (next.userId != current.userId || next.deviceId != current.deviceId) {
      throw const FormatException('Identité renouvelée inattendue.');
    }
    await _persist(next, epoch);
  }

  Future<void> logout() async {
    final current = _session;
    // Local logout takes effect even if the server is unreachable.
    _epoch++;
    _session = null;
    final clearing = _vaultQueue.then((_) => vault.clear());
    _vaultQueue = clearing.catchError((Object _) {});
    await clearing;
    if (current != null) {
      try {
        await _send(
          'auth/logout',
          method: 'POST',
          body: {},
          token: current.accessToken,
        );
      } catch (_) {
        /* No secret retained locally. */
      }
    }
  }

  void close() => _client.close();
}
