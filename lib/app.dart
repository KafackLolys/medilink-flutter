import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/application/auth_controller.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/auth/presentation/connection_unavailable_screen.dart';
import 'features/home/presentation/home_shell.dart';
import 'core/widgets/medilink_logo_mark.dart';
import 'core/widgets/notification_permission_gate.dart';

class MediLinkApp extends StatelessWidget {
  const MediLinkApp({super.key, required this.auth});

  final AuthController auth;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: auth,
      builder: (context, _) => MaterialApp(
        key: ValueKey<String>(auth.initializing ? 'initializing' : auth.signedIn ? 'authenticated' : 'anonymous'),
        title: 'MediLink',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: NotificationPermissionGate(
          child: auth.initializing
              ? const _SessionLoadingScreen()
              : auth.connectionUnavailable
                  ? ConnectionUnavailableScreen(
                      loading: auth.checkingBackend,
                      onRetry: auth.retryStartupConnection,
                      message: auth.startupError,
                      onLogout: auth.signedIn ? auth.signOut : null,
                    )
                  : auth.signedIn
                      ? HomeShell(auth: auth)
                      : LoginScreen(auth: auth),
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
