import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/api/medilink_api.dart';
import '../../../core/config/app_environment.dart';
import '../../../core/data/live_state.dart';
import '../../../core/services/push_notification_service.dart';
import 'auth_error_formatter.dart';

class AuthController extends ChangeNotifier {
  AuthController() {
    MedilinkApi.instance.onSessionExpired = _handleRejectedSession;
  }

  Map<String, dynamic>? _session;
  bool busy = false;
  bool initializing = true;
  bool checkingBackend = false;
  bool connectionUnavailable = false;
  String? error;
  String? startupError;
  Map<String, dynamic>? get user => _session?['user'] as Map<String, dynamic>?;
  bool get signedIn => user != null;
  bool get usesApi => MedilinkApi.instance.isConfigured;
  String get role => user?['role']?.toString() ?? 'patient';
  String get name =>
      '${user?['firstName'] ?? ''} ${user?['lastName'] ?? ''}'.trim();

  Future<void> initialize() async {
    try {
      final restored = await MedilinkApi.instance.restoreSession();
      if (restored != null) _session = restored;

      if (_session != null) {
        // Validate the saved session with the token itself. Checking the API
        // root first can block startup even when the authenticated API routes
        // are available, and does not satisfy the session restoration flow.
        await retryBackendConnection(notify: false);
        if (startupError != null && _session != null) {
          connectionUnavailable = true;
          return;
        }
        await PushNotificationService.instance.registerAuthenticatedDevice();
      }
    } catch (_) {
      if (_session != null) {
        connectionUnavailable = true;
        startupError ??=
            'Impossible de joindre les services MediLink. Réessayez dans quelques instants.';
      }
    } finally {
      initializing = false;
      notifyListeners();
    }
  }

  Future<void> retryStartupConnection() async {
    if (checkingBackend) return;
    checkingBackend = true;
    notifyListeners();
    try {
      connectionUnavailable = false;
      startupError = null;
      if (_session != null) {
        await retryBackendConnection(notify: false);
        if (startupError != null && _session != null) {
          connectionUnavailable = true;
          return;
        }
        await PushNotificationService.instance.registerAuthenticatedDevice();
      } else {
        // There is no saved session to validate. Let the user reach the login
        // screen and report authentication/network errors on the login action.
        connectionUnavailable = false;
      }
    } finally {
      checkingBackend = false;
      notifyListeners();
    }
  }

  Future<void> retryBackendConnection({bool notify = true}) async {
    if (_session == null) return;
    checkingBackend = true;
    startupError = null;
    if (notify) notifyListeners();
    try {
      final response = await MedilinkApi.instance.profile();
      final profileUser = response['user'];
      if (profileUser is Map && _session != null) {
        _session = {
          ..._session!,
          'user': Map<String, dynamic>.from(profileUser),
        };
        await MedilinkApi.instance.setSession(_session!);
      }
    } catch (exception) {
      if (_session != null) startupError = _formatStartupError(exception);
      if (exception is MedilinkApiException && exception.statusCode == 401) {
        error = 'Votre session a expiré. Connectez-vous à nouveau.';
      }
    } finally {
      checkingBackend = false;
      if (notify) notifyListeners();
    }
  }

  String _formatStartupError(Object exception) {
    if (!MedilinkApi.instance.isConfigured) {
      return 'Le serveur MediLink n’est pas configuré. Vérifiez API_BASE_URL dans .env.json.';
    }
    if (exception is MedilinkApiException) {
      final status = exception.statusCode;
      if (status != null && status >= 500) {
        return 'Le serveur MediLink est momentanément indisponible. Réessayez dans quelques instants.';
      }
      if (status == 403) {
        return 'Le serveur a refusé l’accès à ce compte. Vérifiez son statut et ses autorisations.';
      }
      if (status == 401) {
        return 'Votre session a expiré. Connectez-vous à nouveau.';
      }
      if (status == null) {
        return 'Impossible de joindre le serveur MediLink. Vérifiez le démarrage du backend et la connexion réseau.';
      }
    }
    return 'La connexion au serveur MediLink a échoué. Réessayez dans quelques instants.';
  }

  Future<void> updateUserProfile(Map<String, dynamic> updatedUser) async {
    if (_session == null) return;
    _session = {
      ..._session!,
      'user': {...?user, ...updatedUser}
    };
    await MedilinkApi.instance.setSession(_session!);
    notifyListeners();
  }

  /// Opens a session only when the V2 API accepts the credentials.
  Future<void> login(String email, String password) async {
    busy = true;
    error = null;
    notifyListeners();

    try {
      final emailValue = email.trim();
      if (emailValue.isEmpty) {
        throw const FormatException('Saisissez votre e-mail.');
      }
      if (password.isEmpty) {
        throw const FormatException('Saisissez votre mot de passe.');
      }

      if (!MedilinkApi.instance.isConfigured) {
        throw const MedilinkApiException(
          'Le service MediLink n’est pas configuré. Définissez API_BASE_URL.',
        );
      }
      final session = await MedilinkApi.instance.login(emailValue, password);
      final sessionUser = session['user'];
      if (sessionUser is! Map ||
          sessionUser['id'] == null ||
          session['idToken']?.toString().isNotEmpty != true) {
        throw const MedilinkApiException(
          'La réponse du serveur ne contient pas de session valide.',
        );
      }
      _session = session;
      await MedilinkApi.instance.setSession(_session!);
      await PushNotificationService.instance.registerAuthenticatedDevice();
      startupError = null;
      connectionUnavailable = false;
    } catch (exception) {
      if (exception is MedilinkApiException && exception.statusCode == 401) {
        error = 'Email ou mot de passe incorrect.';
      } else {
        error = exception.toString();
      }
    } finally {
      busy = false;
    }
    notifyListeners();
  }

  /// Creates an account through the V2 API.
  Future<void> register(Map<String, dynamic> data) async {
    busy = true;
    error = null;
    notifyListeners();

    try {
      final emailValue = (data['email'] ?? '').toString().trim();
      if (emailValue.isEmpty) {
        throw const FormatException('Saisissez votre e-mail.');
      }
      if ((data['password'] ?? '').toString().isEmpty) {
        throw const FormatException('Saisissez votre mot de passe.');
      }

      if (!MedilinkApi.instance.isConfigured) {
        throw const MedilinkApiException(
          'Le service MediLink n’est pas configuré. Définissez API_BASE_URL.',
        );
      }
      await MedilinkApi.instance.register(data);
    } catch (exception) {
      error = exception.toString();
    } finally {
      busy = false;
    }
    notifyListeners();
  }

  /// Vérifie si un compte Google est déjà enregistré.
  Future<Map<String, dynamic>?> googleStatus(String idToken) async {
    if (!MedilinkApi.instance.isConfigured) {
      throw const MedilinkApiException(
        'Le service MediLink n’est pas configuré. Définissez API_BASE_URL.',
      );
    }
    return MedilinkApi.instance.googleStatus(idToken);
  }

  Future<void> signInWithGoogle(String role) async {
    busy = true;
    error = null;
    notifyListeners();

    try {
      final googleWebClientId = AppEnvironment.googleWebClientId;
      if (googleWebClientId.isEmpty) {
        throw const FormatException(
          'Configurez GOOGLE_WEB_CLIENT_ID avec le Client ID OAuth de type Application Web.',
        );
      }

      final googleSignIn = GoogleSignIn(
        clientId: kIsWeb ? googleWebClientId : null,
        serverClientId: googleWebClientId,
        scopes: <String>['email', 'profile'],
      );

      final account = await googleSignIn.signIn();
      if (account == null) {
        // L'utilisateur a annulé la connexion Google.
        return;
      }

      final googleAuthentication = await account.authentication;
      if (googleAuthentication.idToken == null ||
          googleAuthentication.accessToken == null) {
        throw const FormatException(
          'Google n’a pas fourni de jeton d’identité. Vérifiez le client OAuth Web.',
        );
      }

      if (AppEnvironment.supabaseUrl.isEmpty ||
          AppEnvironment.supabasePublishableKey.isEmpty) {
        throw const FormatException(
          'Configurez SUPABASE_URL et SUPABASE_PUBLISHABLE_KEY pour Google.',
        );
      }
      final supabaseResponse =
          await Supabase.instance.client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: googleAuthentication.idToken!,
        accessToken: googleAuthentication.accessToken!,
      );
      final supabaseSession = supabaseResponse.session;
      if (supabaseSession == null) {
        throw const FormatException('Supabase n’a pas créé de session Google.');
      }
      final supabaseAccessToken = supabaseSession.accessToken;

      if (!MedilinkApi.instance.isConfigured) {
        throw const FormatException(
          'L’API n’est pas configurée. Définissez API_BASE_URL avant de vous connecter avec Google.',
        );
      }

      final status =
          await MedilinkApi.instance.googleStatus(supabaseAccessToken);
      Map<String, dynamic> sessionUser;
      if (status['registered'] == true && status['user'] is Map) {
        sessionUser = Map<String, dynamic>.from(status['user'] as Map);
      } else {
        final completed = await MedilinkApi.instance.googleComplete(
          supabaseAccessToken,
          role,
        );
        final user = completed['user'];
        if (user is! Map) {
          throw const MedilinkApiException(
            'La réponse du serveur ne contient pas de profil MediLink valide.',
          );
        }
        sessionUser = Map<String, dynamic>.from(user);
      }

      if (sessionUser['id'] == null) {
        throw const MedilinkApiException(
          'Le profil MediLink ne contient aucun identifiant utilisateur.',
        );
      }
      final session = <String, dynamic>{
        'user': sessionUser,
        'idToken': supabaseAccessToken,
        'refreshToken': supabaseSession.refreshToken,
        'expiresIn': supabaseSession.expiresIn,
        'tokenType': 'Bearer',
      };
      _session = session;
      await MedilinkApi.instance.setSession(session);
      await PushNotificationService.instance.registerAuthenticatedDevice();
      startupError = null;
    } catch (exception) {
      // Évite de conserver une session OAuth locale incomplète.
      try {
        await Supabase.instance.client.auth.signOut();
      } catch (_) {
        // L'erreur d'authentification initiale reste prioritaire.
      }
      error = exception is PlatformException &&
              exception.code == 'sign_in_failed' &&
              exception.toString().contains('ApiException: 10')
          ? 'Google refuse cette application (code 10). Vérifiez le package com.lolys.medilink et le SHA-1 du certificat Android dans le client OAuth de Google Cloud.'
          : exception is AuthException
              ? _formatSupabaseAuthError(exception)
              : exception.toString();
    } finally {
      busy = false;
    }
    notifyListeners();
  }

  String _formatSupabaseAuthError(AuthException exception) {
    final message = exception.message;
    if (message.toLowerCase().contains('unsupported provider') ||
        message.toLowerCase().contains('provider is not enabled')) {
      return 'La connexion Google est désactivée dans Supabase. Activez le fournisseur Google dans Authentication > Sign In / Providers, puis configurez le Client ID et le Client Secret OAuth Web.';
    }
    if (message.toLowerCase().contains('audience') ||
        message.toLowerCase().contains('client_id')) {
      return 'Supabase a refusé le jeton Google. Dans son fournisseur Google, placez le Client ID Web en premier et ajoutez les Client IDs Android utilisés par cette application.';
    }
    return 'Authentification Supabase impossible : $message';
  }

  /// Demande une réinitialisation de mot de passe par e-mail.
  Future<void> resetPassword(String email) async {
    busy = true;
    error = null;
    notifyListeners();

    try {
      if (AppEnvironment.supabaseUrl.isEmpty ||
          AppEnvironment.supabasePublishableKey.isEmpty) {
        throw const FormatException(
          'La récupération du mot de passe n’est pas configurée. Vérifiez SUPABASE_URL et SUPABASE_PUBLISHABLE_KEY.',
        );
      }
      await Supabase.instance.client.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: 'medilink://auth/reset-password',
      );
    } catch (exception) {
      error = formatPasswordRecoveryError(exception);
    } finally {
      busy = false;
    }
    notifyListeners();
  }

  Future<void> signOut() async {
    try {
      await PushNotificationService.instance.unregisterAuthenticatedDevice();
    } catch (_) {
      // Continue: an unavailable notification endpoint must not block logout.
    }
    try {
      await MedilinkApi.instance.logout();
    } catch (_) {
      // MedilinkApi.logout clears the secure session in its finally block.
    }
    _session = null;
    try {
      await GoogleSignIn().signOut();
      await Supabase.instance.client.auth.signOut();
    } catch (_) {
      // La session locale MediLink est déjà supprimée.
    }
    startupError = null;
    error = null;
    LiveState.clearSession();
    notifyListeners();
  }

  void _handleRejectedSession() {
    if (_session == null) return;
    startupError =
        'Le serveur a refusé la session enregistrée. Elle reste conservée sur cet appareil. Déconnectez-vous explicitement pour vous reconnecter.';
    connectionUnavailable = true;
    error = startupError;
    notifyListeners();
  }
}
