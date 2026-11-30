import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/application/auth_controller.dart';
import 'features/auth/application/auth_error_formatter.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/auth/presentation/password_recovery_screen.dart';
import 'features/auth/presentation/connection_unavailable_screen.dart';
import 'features/home/presentation/home_shell.dart';
import 'core/widgets/medilink_logo_mark.dart';
import 'core/widgets/notification_permission_gate.dart';

class MediLinkApp extends StatefulWidget {
  const MediLinkApp({super.key, required this.auth});

  final AuthController auth;

  @override
  State<MediLinkApp> createState() => _MediLinkAppState();
}

class _MediLinkAppState extends State<MediLinkApp> {
  StreamSubscription<Uri>? _linkSubscription;
  bool _recoverySession = false;
  String? _recoveryError;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _linkSubscription = AppLinks().uriLinkStream.listen(
            _handleRecoveryLink,
            onError: (Object error) => _showRecoveryError(error),
          );
      unawaited(_loadInitialLink());
    }
  }

  Future<void> _loadInitialLink() async {
    try {
      final uri = await AppLinks().getInitialLink();
      if (uri != null) await _handleRecoveryLink(uri);
    } catch (error) {
      _showRecoveryError(error);
    }
  }

  Future<void> _handleRecoveryLink(Uri uri) async {
    if (uri.scheme != 'medilink' ||
        uri.host != 'auth' ||
        !uri.path.contains('reset-password')) {
      return;
    }
    try {
      final response =
          await Supabase.instance.client.auth.getSessionFromUrl(uri);
      if (!mounted) return;
      setState(() {
        _recoverySession = response.redirectType == 'recovery';
        _recoveryError = _recoverySession
            ? null
            : 'Ce lien ne correspond pas à une récupération de mot de passe.';
      });
    } catch (error) {
      _showRecoveryError(error);
    }
  }

  void _showRecoveryError(Object error) {
    if (!mounted) return;
    setState(() {
      _recoverySession = true;
      _recoveryError = formatPasswordRecoveryError(error);
    });
  }

  void _finishRecovery() {
    setState(() {
      _recoverySession = false;
      _recoveryError = null;
    });
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.auth,
      builder: (context, _) => MaterialApp(
        key: ValueKey<String>(widget.auth.initializing
            ? 'initializing'
            : widget.auth.signedIn
                ? 'authenticated'
                : 'anonymous'),
        title: 'MediLink',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: _recoverySession || _recoveryError != null
            ? PasswordRecoveryScreen(
                auth: widget.auth,
                recoverySession: _recoverySession,
                initialError: _recoveryError,
                onFinished: _finishRecovery,
              )
            : NotificationPermissionGate(
                child: widget.auth.initializing
                    ? const _SessionLoadingScreen()
                    : widget.auth.connectionUnavailable
                        ? ConnectionUnavailableScreen(
                            loading: widget.auth.checkingBackend,
                            onRetry: widget.auth.retryStartupConnection,
                            message: widget.auth.startupError,
                            onLogout: widget.auth.signedIn
                                ? widget.auth.signOut
                                : null,
                          )
                        : widget.auth.signedIn
                            ? HomeShell(auth: widget.auth)
                            : LoginScreen(auth: widget.auth),
              ),
      ),
    );
  }
}

class _SessionLoadingScreen extends StatelessWidget {
  const _SessionLoadingScreen();

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MedilinkLogoMark(size: 40),
              SizedBox(height: 20),
              CircularProgressIndicator(),
            ],
          ),
        ),
      );
}
