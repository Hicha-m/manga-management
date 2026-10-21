import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:manga_management/sync/account_dialog.dart';
import 'package:manga_management/sync/api_connection.dart';

class _Vault implements SessionVault {
  String? value = 'existing-session-marker';
  int writes = 0;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String next) async {
    writes++;
    value = next;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

const _password = 'Synthetic owner password 2026!';
const _code = '012345';

Future<void> enter(WidgetTester tester, String field, String value) async {
  final finder = find.byKey(Key(field));
  await tester.ensureVisible(finder);
  await tester.enterText(finder, value);
  await tester.pump();
}

Future<void> submit(WidgetTester tester) async {
  final finder = find.byKey(const Key('account-submit'));
  await tester.ensureVisible(finder);
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  await tester.pumpAndSettle();
}

void main() {
  test(
    'registration needing proof stops before login or any secure vault write',
    () async {
      final vault = _Vault();
      final paths = <String>[];
      final api = ApiConnection(
        'https://example.invalid',
        vault: vault,
        transport: MockClient((request) async {
          paths.add(request.url.path);
          return http.Response(
            jsonEncode({
              'message': 'generic',
              'verification_required': true,
              'delivery_mode': 'local_mailbox',
            }),
            202,
          );
        }),
      );
      await expectLater(
        api.login(
          email: 'synthetic@example.invalid',
          password: _password,
          deviceId: 'device',
          platform: 'WINDOWS',
          register: true,
        ),
        throwsA(
          isA<ApiError>().having(
            (e) => e.code,
            'code',
            'EMAIL_VERIFICATION_REQUIRED',
          ),
        ),
      );
      expect(paths, ['/v1/auth/register']);
      expect(vault.writes, 0);
      expect(vault.value, 'existing-session-marker');
      expect(api.session, isNull);
      api.close();
    },
  );
  test('anonymous email operations use bodies, no credentials in URL/auth header and no implicit session', () async {
    final vault = _Vault();
    final requests = <http.Request>[];
    final api = ApiConnection(
      'https://example.invalid',
      vault: vault,
      transport: MockClient((request) async {
        requests.add(request);
        return http.Response(
          request.url.path.endsWith('request') ? '{}' : '',
          request.url.path.endsWith('request') ? 202 : 204,
        );
      }),
    );
    await api.requestEmailCode('synthetic@example.invalid', reset: false);
    await api.completeEmailCode(
      email: 'synthetic@example.invalid',
      code: _code,
      newPassword: _password,
      reset: false,
    );
    await api.requestEmailCode('synthetic@example.invalid', reset: true);
    await api.completeEmailCode(
      email: 'synthetic@example.invalid',
      code: _code,
      newPassword: _password,
      reset: true,
    );
    expect(requests.map((r) => r.url.path), [
      '/v1/auth/email/confirmation-request',
      '/v1/auth/email/confirm',
      '/v1/auth/password/reset-request',
      '/v1/auth/password/reset',
    ]);
    expect(
      requests.every(
        (r) =>
            r.method == 'POST' &&
            !r.headers.containsKey('authorization') &&
            r.url.query.isEmpty,
      ),
      isTrue,
    );
    expect((jsonDecode(requests.last.body) as Map)['new_password'], _password);
    expect(vault.writes, 0);
    expect(api.session, isNull);
    api.close();
  });
  testWidgets(
    'signup requires proof, locks its origin and returns to login without a session',
    (tester) async {
      final vault = _Vault();
      final requests = <http.Request>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AccountDialog(
              deviceId: 'device',
              vault: vault,
              initialServer: 'https://example.invalid',
              apiFactory: (url, v) => ApiConnection(
                url,
                vault: v,
                transport: MockClient((request) async {
                  requests.add(request);
                  return request.url.path.endsWith('/register')
                      ? http.Response('{"verification_required":true}', 202)
                      : http.Response('', 204);
                }),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Créer un compte'));
      await tester.pump();
      await enter(tester, 'account-email', 'synthetic@example.invalid');
      await enter(tester, 'account-password', _password);
      await enter(tester, 'account-password-repeat', _password);
      await submit(tester);
      expect(requests.map((r) => r.url.path), ['/v1/auth/register']);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('account-server')))
            .readOnly,
        isTrue,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('account-email')))
            .readOnly,
        isTrue,
      );
      await enter(tester, 'account-code', '12x456');
      await submit(tester);
      expect(
        find.text('Saisissez les 6 chiffres du code reçu.'),
        findsOneWidget,
      );
      expect(requests.length, 1);
      await enter(tester, 'account-code', _code);
      await submit(tester);
      expect(
        find.text('Adresse confirmée. Vous pouvez maintenant vous connecter.'),
        findsOneWidget,
      );
      expect(requests.length, 2);
      expect(requests.last.url.path, '/v1/auth/email/confirm');
      expect(vault.writes, 0);
      expect(vault.value, 'existing-session-marker');
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('account-password')))
            .controller!
            .text,
        isEmpty,
      );
      expect(find.byKey(const Key('account-code')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'password recovery checks matching passwords and never auto logs in after proof',
    (tester) async {
      final vault = _Vault();
      final requests = <http.Request>[];
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AccountDialog(
              deviceId: 'device',
              vault: vault,
              initialServer: 'https://example.invalid',
              apiFactory: (url, v) => ApiConnection(
                url,
                vault: v,
                transport: MockClient((request) async {
                  requests.add(request);
                  return http.Response(
                    request.url.path.endsWith('-request') ? '{}' : '',
                    request.url.path.endsWith('-request') ? 202 : 204,
                  );
                }),
              ),
            ),
          ),
        ),
      );
      await tester.ensureVisible(find.text('Mot de passe oublié'));
      await tester.tap(find.text('Mot de passe oublié'));
      await tester.pump();
      await enter(tester, 'account-email', 'synthetic@example.invalid');
      await submit(tester);
      await enter(tester, 'account-code', _code);
      await enter(tester, 'account-password', _password);
      await enter(
        tester,
        'account-password-repeat',
        'Different password 2026!',
      );
      await submit(tester);
      expect(
        find.text('Les deux mots de passe doivent être identiques.'),
        findsOneWidget,
      );
      expect(requests.length, 1);
      await enter(tester, 'account-password-repeat', _password);
      await submit(tester);
      expect(find.textContaining('Mot de passe modifié.'), findsOneWidget);
      expect(requests.length, 2);
      expect(requests.last.url.path, '/v1/auth/password/reset');
      expect(vault.writes, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'invalid proof remains editable and returning to login clears secrets',
    (tester) async {
      final vault = _Vault();
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AccountDialog(
              deviceId: 'device',
              vault: vault,
              initialServer: 'https://example.invalid',
              apiFactory: (url, v) => ApiConnection(
                url,
                vault: v,
                transport: MockClient((request) async {
                  calls++;
                  return request.url.path.endsWith('-request')
                      ? http.Response('{}', 202)
                      : http.Response(
                          '{"error":{"code":"INVALID_EMAIL_PROOF","message":"Code invalide ou expiré."}}',
                          400,
                          headers: {
                            'content-type': 'application/json; charset=utf-8',
                          },
                        );
                }),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Confirmer mon adresse'));
      await tester.pump();
      await enter(tester, 'account-email', 'synthetic@example.invalid');
      await submit(tester);
      await enter(tester, 'account-code', _code);
      await enter(tester, 'account-password', _password);
      await enter(tester, 'account-password-repeat', _password);
      await submit(tester);
      expect(find.text('Code invalide ou expiré.'), findsOneWidget);
      expect(calls, 2);
      expect(vault.writes, 0);
      await tester.ensureVisible(find.text('Retour à la connexion'));
      await tester.tap(find.text('Retour à la connexion'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('account-code')), findsNothing);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('account-password')))
            .controller!
            .text,
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
}
