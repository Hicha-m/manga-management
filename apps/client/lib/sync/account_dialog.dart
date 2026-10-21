import 'dart:io';

import 'package:flutter/material.dart';

import 'api_connection.dart';

Future<ApiConnection?> showAccountDialog(
  BuildContext context,
  String deviceId,
  SessionVault vault,
) async {
  final url = TextEditingController(
    text: const String.fromEnvironment(
      'MANGA_API_URL',
      defaultValue: 'https://',
    ),
  );
  final email = TextEditingController();
  final password = TextEditingController();
  var busy = false;
  var register = false;
  String? error;
  try {
    return await showDialog<ApiConnection>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(register ? 'Créer un compte' : 'Se connecter'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: url,
                    enabled: !busy,
                    decoration: const InputDecoration(
                      labelText: 'Adresse du serveur',
                      hintText: 'https://mon-serveur',
                    ),
                  ),
                  TextField(
                    controller: email,
                    enabled: !busy,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'E-mail'),
                  ),
                  TextField(
                    controller: password,
                    enabled: !busy,
                    obscureText: true,
                    enableSuggestions: false,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Mot de passe (12 caractères minimum)',
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Créer un nouveau compte'),
                    value: register,
                    onChanged: busy
                        ? null
                        : (value) => update(() => register = value),
                  ),
                  const Text(
                    'La bibliothèque locale reste disponible séparément. Les lectures du compte sont conservées pour une utilisation hors ligne.',
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(error!),
                    ),
                  if (busy) const LinearProgressIndicator(),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      update(() {
                        busy = true;
                        error = null;
                      });
                      ApiConnection? connection;
                      try {
                        connection = ApiConnection(url.text, vault: vault);
                        await connection.login(
                          email: email.text.trim(),
                          password: password.text,
                          deviceId: deviceId,
                          platform: Platform.isAndroid ? 'ANDROID' : 'WINDOWS',
                          register: register,
                        );
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, connection);
                        } else {
                          connection.close();
                        }
                      } catch (failure) {
                        connection?.close();
                        if (dialogContext.mounted) {
                          update(() {
                            error = failure is ApiError
                                ? failure.message
                                : failure is FormatException
                                ? failure.message
                                : 'Connexion impossible. Vérifiez le serveur et le stockage sécurisé.';
                            busy = false;
                          });
                        }
                      }
                    },
              child: Text(register ? 'Créer et se connecter' : 'Se connecter'),
            ),
          ],
        ),
      ),
    );
  } finally {
    url.dispose();
    email.dispose();
    password.dispose();
  }
}
