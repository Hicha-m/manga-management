// Explicit local-only integration: synthetic addresses, operator CLI, no email provider.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:manga_management/sync/api_connection.dart';
import 'package:uuid/uuid.dart';

class _Vault implements SessionVault {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async => this.value = value;
  @override
  Future<void> clear() async => value = null;
}

void main() {
  test('local mailbox confirmation and recovery over actual HTTP revoke prior sessions', () async {
    final env = Platform.environment;
    final url = env['MANGA_SYNC_URL']!;
    final vault = _Vault();
    final api = ApiConnection(url, vault: vault, allowLocalHttp: true);
    addTearDown(api.close);
    final email = 'live-mail-${const Uuid().v4()}@example.invalid';
    final device = const Uuid().v4();
    const password = 'Synthetic owner password 2026!';
    const replacement = 'Synthetic recovered password 2026!';

    Future<String> code(String purpose) async {
      final result = await Process.run(
        'dotnet',
        [
          env['MANGA_EMAIL_API_DLL']!,
          '--contentRoot',
          env['MANGA_EMAIL_CONTENT_ROOT']!,
          '--local-mailbox',
        ],
        environment: {'Logging__LogLevel__Default': 'Error'},
      );
      // Do not print mailbox contents or command output in diagnostics.
      expect(result.exitCode, 0, reason: 'Local mailbox CLI must succeed');
      final messages = jsonDecode(result.stdout as String) as List;
      return (messages.cast<Map>().firstWhere(
            (m) => m['recipient'] == email && m['purpose'] == purpose,
          )['code'])
          as String;
    }

    final registration = await api.registerPassword(
      email: email,
      password: password,
      deviceId: device,
      platform: 'WINDOWS',
    );
    expect(registration['verification_required'], true);
    expect(registration['delivery_mode'], 'local_mailbox');
    expect(vault.value, isNull);
    await api.completeEmailCode(
      email: email,
      code: await code('CONFIRM_EMAIL'),
      newPassword: password,
      reset: false,
    );
    expect(vault.value, isNull);
    await api.login(
      email: email,
      password: password,
      deviceId: device,
      platform: 'WINDOWS',
    );
    final previous = api.session!.accessToken;
    await api.requestEmailCode(email, reset: true);
    await api.completeEmailCode(
      email: email,
      code: await code('RESET_PASSWORD'),
      newPassword: replacement,
      reset: true,
    );
    final rejected = await http.get(
      Uri.parse('$url/v1/me'),
      headers: {'authorization': 'Bearer $previous'},
    );
    expect(rejected.statusCode, 401);
    await expectLater(
      api.login(
        email: email,
        password: password,
        deviceId: device,
        platform: 'WINDOWS',
      ),
      throwsA(isA<ApiError>()),
    );
    await api.login(
      email: email,
      password: replacement,
      deviceId: device,
      platform: 'WINDOWS',
    );
    expect((await api.request('me'))['device_id'], device);
  });
}
