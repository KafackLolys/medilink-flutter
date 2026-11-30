import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../application/auth_controller.dart';
import '../application/auth_error_formatter.dart';

class PasswordRecoveryScreen extends StatefulWidget {
  const PasswordRecoveryScreen({
    super.key,
    required this.auth,
    required this.recoverySession,
    required this.onFinished,
    this.initialError,
  });

  final AuthController auth;
  final bool recoverySession;
  final VoidCallback onFinished;
  final String? initialError;

  @override
  State<PasswordRecoveryScreen> createState() => _PasswordRecoveryScreenState();
}

class _PasswordRecoveryScreenState extends State<PasswordRecoveryScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = widget.initialError;
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _sendLink() async {
    final email = _email.text.trim();
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(email)) {
      setState(() => _error = 'Saisissez une adresse e-mail valide.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    await widget.auth.resetPassword(email);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = widget.auth.error;
      _sent = widget.auth.error == null;
    });
  }

  Future<void> _savePassword() async {
    if (_password.text.length < 8) {
      setState(() =>
          _error = 'Le mot de passe doit contenir au moins 8 caractères.');
      return;
    }
    if (_password.text != _confirmation.text) {
      setState(() => _error = 'Les mots de passe ne correspondent pas.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(password: _password.text),
      );
      await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
      if (!mounted) return;
      widget.onFinished();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Mot de passe modifié. Connectez-vous avec votre nouveau mot de passe.')),
      );
    } on AuthException catch (error) {
      if (mounted) {
        setState(() => _error = formatPasswordRecoveryError(error));
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = formatPasswordRecoveryError(error));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSetPassword = widget.recoverySession;
    return Scaffold(
      appBar: AppBar(
        title: Text(
            canSetPassword ? 'Nouveau mot de passe' : 'Mot de passe oublié'),
        leading: IconButton(
          tooltip: 'Retour à la connexion',
          onPressed: widget.onFinished,
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 470),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                    canSetPassword
                        ? Icons.lock_reset_rounded
                        : Icons.mark_email_read_outlined,
                    size: 54,
                    color: const Color(0xff2563eb)),
                const SizedBox(height: 20),
                Text(
                  canSetPassword
                      ? 'Choisissez un nouveau mot de passe'
                      : 'Récupérez votre compte',
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Text(
                  canSetPassword
                      ? 'Votre nouveau mot de passe doit contenir au moins 8 caractères.'
                      : _sent
                          ? 'Si cette adresse correspond à un compte, un lien sécurisé vient d’être envoyé. Ouvrez-le sur cet appareil pour continuer.'
                          : 'Un lien sécurisé vous permettra de choisir un nouveau mot de passe.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: const Color(0xff64748b)),
                ),
                const SizedBox(height: 28),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(_error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  ),
                if (canSetPassword) ...[
                  TextField(
                    controller: _password,
                    obscureText: true,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: const InputDecoration(
                        labelText: 'Nouveau mot de passe',
                        prefixIcon: Icon(Icons.lock_outline)),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _confirmation,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: 'Confirmer le mot de passe',
                        prefixIcon: Icon(Icons.lock_outline)),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _busy ? null : _savePassword,
                    child: _busy
                        ? const CircularProgressIndicator()
                        : const Text('Enregistrer le mot de passe'),
                  ),
                ] else if (!_sent) ...[
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                        labelText: 'Adresse e-mail',
                        prefixIcon: Icon(Icons.email_outlined)),
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _busy ? null : _sendLink,
                    child: _busy
                        ? const CircularProgressIndicator()
                        : const Text('Envoyer le lien'),
                  ),
                ] else
                  OutlinedButton(
                      onPressed: widget.onFinished,
                      child: const Text('Retour à la connexion')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
