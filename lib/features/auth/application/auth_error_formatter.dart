import 'package:supabase_flutter/supabase_flutter.dart';

/// Converts Supabase/network exceptions into messages suitable for end users.
String formatPasswordRecoveryError(Object error) {
  if (error is AuthException) {
    final code = error.code?.toLowerCase() ?? '';
    final message = error.message.toLowerCase();
    final status = error.statusCode;

    if (code == 'over_email_send_rate_limit' ||
        (status == '429' &&
            (message.contains('email') || message.contains('rate limit')))) {
      return 'Trop de demandes ont été envoyées récemment. Attendez quelques minutes avant de réessayer.';
    }
    if (code == 'weak_password' || message.contains('password should be')) {
      return 'Ce mot de passe est trop facile à deviner. Choisissez-en un plus long et plus difficile à deviner.';
    }
    if (code == 'otp_expired' ||
        code == 'flow_state_expired' ||
        code == 'invalid_token' ||
        message.contains('expired') ||
        message.contains('invalid')) {
      return 'Ce lien de réinitialisation n’est plus valide ou a expiré. Demandez un nouvel e-mail.';
    }
    if (status == '429') {
      return 'Trop de tentatives ont été effectuées. Patientez un moment avant de réessayer.';
    }
    if (status == '500' ||
        status == '502' ||
        status == '503' ||
        error is AuthRetryableFetchException) {
      return 'Le service de récupération est momentanément indisponible. Réessayez dans quelques instants.';
    }
  }

  final message = error.toString().toLowerCase();
  if (message.contains('socketexception') ||
      message.contains('failed host lookup') ||
      message.contains('network is unreachable') ||
      message.contains('timeout')) {
    return 'Connexion impossible au service. Vérifiez votre accès Internet puis réessayez.';
  }

  return 'Une erreur est survenue. Réessayez dans quelques instants.';
}
