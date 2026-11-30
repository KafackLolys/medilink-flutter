import 'package:flutter_test/flutter_test.dart';
import 'package:medilink_flutter/features/auth/application/auth_error_formatter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('formatPasswordRecoveryError', () {
    test('explains that the user should wait after the email limit is reached',
        () {
      final error = AuthApiException(
        'email rate limit exceeded',
        statusCode: '429',
        code: 'over_email_send_rate_limit',
      );

      expect(
        formatPasswordRecoveryError(error),
        'Trop de demandes ont été envoyées récemment. Attendez quelques minutes avant de réessayer.',
      );
    });

    test('suggests requesting a new link when the recovery link expired', () {
      const error = AuthApiException(
        'Email link is invalid or has expired',
        statusCode: '403',
        code: 'otp_expired',
      );

      expect(
        formatPasswordRecoveryError(error),
        'Ce lien de réinitialisation n’est plus valide ou a expiré. Demandez un nouvel e-mail.',
      );
    });

    test('never displays raw server details for an unknown error', () {
      expect(
        formatPasswordRecoveryError(Exception('raw internal trace')),
        'Une erreur est survenue. Réessayez dans quelques instants.',
      );
    });
  });
}
