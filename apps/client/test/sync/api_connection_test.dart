import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:manga_management/sync/api_connection.dart';

class MemoryVault implements SessionVault {
  String? value;
  bool failWrite = false;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async {
    if (failWrite) throw StateError('Synthetic secure storage failure');
    this.value = value;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

AccountSession session() => const AccountSession(
  baseUrl: 'https://example.invalid',
  userId: 'user-a',
  deviceId: 'device-a',
  accessToken: 'old-access',
  refreshToken: 'old-refresh',
);
Map<String, Object?> tokens() => {
  'user_id': 'user-a',
  'device_id': 'device-a',
  'access_token': 'new-access',
  'refresh_token': 'new-refresh',
};

void main() {
  test('unsafe server addresses and cross-server sessions are refused before transport', () {
    for (final url in [
      'http://remote.invalid',
      'https://user:password@example.invalid',
      'https://example.invalid/path',
      'https://example.invalid?token=abc',
    ]) {
      expect(
        () => ApiConnection(url, vault: MemoryVault(), allowLocalHttp: false),
        throwsFormatException,
      );
    }
    expect(
      () => ApiConnection(
        'https://other.invalid',
        vault: MemoryVault(),
        session: session(),
      ),
      throwsFormatException,
    );
    expect(
      () => ApiConnection(
        'http://127.0.0.1:5080',
        vault: MemoryVault(),
        allowLocalHttp: false,
      ),
      throwsFormatException,
    );
    final local = ApiConnection(
      'http://127.0.0.1:5080',
      vault: MemoryVault(),
      allowLocalHttp: true,
    );
    local.close();
  });
  test(
    'overlapping expired requests rotate exactly once and persist before retry',
    () async {
      final vault = MemoryVault();
      var refreshes = 0;
      final connection = ApiConnection(
        'https://example.invalid',
        vault: vault,
        session: session(),
        transport: MockClient((request) async {
          expect(request.followRedirects, isFalse);
          if (request.url.path.endsWith('/refresh')) {
            refreshes++;
            await Future<void>.delayed(const Duration(milliseconds: 10));
            return http.Response(jsonEncode(tokens()), 200);
          }
          if (request.headers['authorization'] == 'Bearer old-access') {
            return http.Response(
              '{"error":{"code":"AUTH_REQUIRED","message":"expired"}}',
              401,
            );
          }
          expect(vault.value, isNotNull);
          return http.Response('{"id":"user-a"}', 200);
        }),
      );
      await Future.wait([
        connection.request('me'),
        connection.request('devices'),
      ]);
      expect(refreshes, 1);
      expect(connection.session!.accessToken, 'new-access');
      expect(vault.value, contains('new-refresh'));
      connection.close();
    },
  );
  test(
    'logout during an in-flight refresh cannot restore stored credentials',
    () async {
      final vault = MemoryVault();
      final started = Completer<void>();
      final finish = Completer<void>();
      final connection = ApiConnection(
        'https://example.invalid',
        vault: vault,
        session: session(),
        transport: MockClient((request) async {
          if (request.url.path.endsWith('/refresh')) {
            started.complete();
            await finish.future;
            return http.Response(jsonEncode(tokens()), 200);
          }
          if (request.url.path.endsWith('/logout')) {
            return http.Response('', 204);
          }
          return http.Response(
            '{"error":{"code":"AUTH_REQUIRED","message":"expired"}}',
            401,
          );
        }),
      );
      final request = connection.request('me');
      final assertion = expectLater(request, throwsA(isA<ApiError>()));
      await started.future;
      await connection.logout();
      finish.complete();
      await assertion;
      expect(connection.session, isNull);
      expect(vault.value, isNull);
      connection.close();
    },
  );
  test(
    'secure storage failures never silently keep a logged-in session',
    () async {
      final vault = MemoryVault()..failWrite = true;
      final connection = ApiConnection(
        'https://example.invalid',
        vault: vault,
        transport: MockClient(
          (_) async => http.Response(jsonEncode(tokens()), 200),
        ),
      );
      await expectLater(
        connection.login(
          email: 'synthetic@example.invalid',
          password: 'Synthetic password',
          deviceId: 'device-a',
          platform: 'WINDOWS',
        ),
        throwsStateError,
      );
      expect(connection.session, isNull);
      expect(vault.value, isNull);
      connection.close();
    },
  );
  test('an HTTP redirect never triggers credential forwarding', () async {
    final connection = ApiConnection(
      'https://example.invalid',
      vault: MemoryVault(),
      session: session(),
      transport: MockClient((request) async {
        expect(request.followRedirects, isFalse);
        return http.Response(
          '',
          302,
          headers: {'location': 'https://other.invalid'},
        );
      }),
    );
    await expectLater(connection.request('me'), throwsA(isA<ApiError>()));
    connection.close();
  });
}
