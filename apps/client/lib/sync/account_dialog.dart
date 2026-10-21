import 'dart:io';

import 'package:flutter/material.dart';

import 'api_connection.dart';

typedef AccountApiFactory = ApiConnection Function(
  String url,
  SessionVault vault,
);
Future<ApiConnection?> showAccountDialog(
  BuildContext context,
  String deviceId,
  SessionVault vault,
) => showDialog<ApiConnection>(
  context: context,
  barrierDismissible: false,
  builder: (_) => AccountDialog(deviceId: deviceId, vault: vault),
);

enum _Step {
  login,
  register,
  requestConfirmation,
  confirm,
  requestReset,
  reset,
}

class AccountDialog extends StatefulWidget {
  const AccountDialog({
    super.key,
    required this.deviceId,
    required this.vault,
    this.apiFactory,
    this.initialServer = const String.fromEnvironment(
      'MANGA_API_URL',
      defaultValue: 'https://',
    ),
  });
  final String deviceId, initialServer;
  final SessionVault vault;
  final AccountApiFactory? apiFactory;
  @override
  State<AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<AccountDialog> {
  late final _url = TextEditingController(text: widget.initialServer);
  final _email = TextEditingController(),
      _password = TextEditingController(),
      _repeat = TextEditingController(),
      _code = TextEditingController();
  _Step _step = _Step.login;
  bool _busy = false;
  String? _error, _notice, _proofServer, _proofEmail;
  bool get _proof => _step == _Step.confirm || _step == _Step.reset;
  bool get _needsPassword =>
      _step == _Step.login || _step == _Step.register || _proof;
  String get _title => switch (_step) {
    _Step.login => 'Se connecter',
    _Step.register => 'Créer un compte',
    _Step.requestConfirmation || _Step.confirm => 'Confirmer mon adresse',
    _Step.requestReset || _Step.reset => 'Réinitialiser le mot de passe',
  };
  String get _action => switch (_step) {
    _Step.login => 'Se connecter',
    _Step.register => 'Créer le compte',
    _Step.requestConfirmation || _Step.requestReset => 'Demander un code',
    _Step.confirm => 'Confirmer mon adresse',
    _Step.reset => 'Changer le mot de passe',
  };
  void _change(_Step step) {
    setState(() {
      _step = step;
      _error = null;
      _notice = null;
      _proofServer = null;
      _proofEmail = null;
      _password.clear();
      _repeat.clear();
      _code.clear();
    });
  }

  void _prepare(_Step step, ApiConnection api, {String? deliveryMode}) {
    _step = step;
    _proofServer = api.base.toString();
    _proofEmail = _email.text.trim();
    _code.clear();
    _notice = deliveryMode == 'local_mailbox'
        ? 'Si le compte est éligible, le code à 6 chiffres est disponible dans la boîte de test locale du serveur. Il expire après 10 minutes.'
        : 'Si le compte est éligible, utilisez le code à 6 chiffres du dernier message reçu. Il expire après 10 minutes. Vérifiez aussi les courriers indésirables.';
  }

  Future<void> _submit() async {
    if (_needsPassword &&
        (_password.text.length < 12 || _password.text.length > 128)) {
      setState(
        () => _error = 'Le mot de passe doit contenir de 12 à 128 caractères.',
      );
      return;
    }
    if (_needsPassword &&
        _step != _Step.login &&
        _password.text != _repeat.text) {
      setState(
        () => _error = 'Les deux mots de passe doivent être identiques.',
      );
      return;
    }
    if (_proof && !RegExp(r'^[0-9]{6}$').hasMatch(_code.text.trim())) {
      setState(() => _error = 'Saisissez les 6 chiffres du code reçu.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    ApiConnection? api;
    var keep = false;
    try {
      api =
          widget.apiFactory?.call(_url.text, widget.vault) ??
          ApiConnection(_url.text, vault: widget.vault);
      if (_proof &&
          (api.base.toString() != _proofServer ||
              _email.text.trim() != _proofEmail)) {
        throw const FormatException(
          'Recommencez la demande après un changement d’adresse ou de serveur.',
        );
      }
      final platform = Platform.isAndroid ? 'ANDROID' : 'WINDOWS';
      switch (_step) {
        case _Step.login:
          await api.login(
            email: _email.text.trim(),
            password: _password.text,
            deviceId: widget.deviceId,
            platform: platform,
          );
          if (mounted) {
            keep = true;
            Navigator.pop(context, api);
          }
        case _Step.register:
          final response = await api.registerPassword(
            email: _email.text.trim(),
            password: _password.text,
            deviceId: widget.deviceId,
            platform: platform,
          );
          if (response['verification_required'] == true) {
            if (mounted) {
              setState(
                () => _prepare(
                  _Step.confirm,
                  api!,
                  deliveryMode: response['delivery_mode'] as String?,
                ),
              );
            }
          } else {
            await api.login(
              email: _email.text.trim(),
              password: _password.text,
              deviceId: widget.deviceId,
              platform: platform,
            );
            if (mounted) {
              keep = true;
              Navigator.pop(context, api);
            }
          }
        case _Step.requestConfirmation:
        case _Step.requestReset:
          final reset = _step == _Step.requestReset;
          await api.requestEmailCode(_email.text.trim(), reset: reset);
          if (mounted) {
            setState(() => _prepare(reset ? _Step.reset : _Step.confirm, api!));
          }
        case _Step.confirm:
        case _Step.reset:
          final reset = _step == _Step.reset;
          await api.completeEmailCode(
            email: _email.text.trim(),
            code: _code.text.trim(),
            newPassword: _password.text,
            reset: reset,
          );
          if (mounted) {
            setState(() {
              _step = _Step.login;
              _proofServer = null;
              _proofEmail = null;
              _code.clear();
              _password.clear();
              _repeat.clear();
              _notice = reset
                  ? 'Mot de passe modifié. Les sessions précédentes ont été révoquées. Reconnectez-vous.'
                  : 'Adresse confirmée. Vous pouvez maintenant vous connecter.';
            });
          }
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ApiError
              ? error.message
              : error is FormatException
              ? error.message
              : 'Opération impossible. Vérifiez le serveur et réessayez.',
        );
      }
    } finally {
      if (!keep) api?.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    for (final controller in [_url, _email, _password, _repeat, _code]) {
      controller.clear();
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: Text(_title),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('account-server'),
                controller: _url,
                enabled: !_busy,
                readOnly: _proof,
                decoration: const InputDecoration(
                  labelText: 'Adresse du serveur',
                  hintText: 'https://mon-serveur',
                ),
              ),
              TextField(
                key: const Key('account-email'),
                controller: _email,
                enabled: !_busy,
                readOnly: _proof,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'E-mail'),
              ),
              if (_proof)
                TextField(
                  key: const Key('account-code'),
                  controller: _code,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  enabled: !_busy,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Code reçu',
                    helperText: '6 chiffres · valable 10 minutes.',
                  ),
                ),
              if (_needsPassword)
                TextField(
                  key: const Key('account-password'),
                  controller: _password,
                  enabled: !_busy,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: _proof
                        ? 'Nouveau mot de passe (12 caractères minimum)'
                        : 'Mot de passe (12 caractères minimum)',
                  ),
                ),
              if (_needsPassword && _step != _Step.login)
                TextField(
                  key: const Key('account-password-repeat'),
                  controller: _repeat,
                  enabled: !_busy,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Répéter le mot de passe',
                  ),
                ),
              if (_step == _Step.login)
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: _busy ? null : () => _change(_Step.register),
                      child: const Text('Créer un compte'),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => _change(_Step.requestConfirmation),
                      child: const Text('Confirmer mon adresse'),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => _change(_Step.requestReset),
                      child: const Text('Mot de passe oublié'),
                    ),
                  ],
                ),
              if (_proof)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => _change(
                          _step == _Step.reset
                              ? _Step.requestReset
                              : _Step.requestConfirmation,
                        ),
                  child: const Text('Demander un nouveau code'),
                ),
              if (_notice != null) Text(_notice!),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!),
                ),
              if (_busy) const LinearProgressIndicator(),
            ],
          ),
        ),
      ),
      actions: [
        if (_step != _Step.login)
          TextButton(
            onPressed: _busy ? null : () => _change(_Step.login),
            child: const Text('Retour à la connexion'),
          ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          key: const Key('account-submit'),
          onPressed: _busy ? null : _submit,
          child: Text(_action),
        ),
      ],
    ),
  );
}
