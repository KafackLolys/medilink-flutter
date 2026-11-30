/// Build-time configuration supplied through --dart-define-from-file=.env.json.
class AppEnvironment {
  AppEnvironment._();

  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  /// OAuth client ID for the Google Web application. Android uses this as its
  /// server client ID so Google returns an ID token accepted by Supabase.
  /// Keep GOOGLE_CLIENT_ID as a backwards-compatible fallback for local envs.
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: String.fromEnvironment('GOOGLE_CLIENT_ID'),
  );
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabasePublishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static const String firebaseWebApiKey =
      String.fromEnvironment('FIREBASE_WEB_API_KEY');
  static const String firebaseWebAppId =
      String.fromEnvironment('FIREBASE_WEB_APP_ID');
  static const String firebaseWebMessagingSenderId =
      String.fromEnvironment('FIREBASE_WEB_MESSAGING_SENDER_ID');
  static const String firebaseWebProjectId =
      String.fromEnvironment('FIREBASE_WEB_PROJECT_ID');
  static const String firebaseWebAuthDomain =
      String.fromEnvironment('FIREBASE_WEB_AUTH_DOMAIN');
  static const String firebaseWebVapidKey =
      String.fromEnvironment('FIREBASE_WEB_VAPID_KEY');
}
