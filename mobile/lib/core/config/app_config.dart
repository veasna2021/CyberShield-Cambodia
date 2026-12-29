class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:18080/api/v1',
  );

  static const bool googleSignInConfigured = bool.fromEnvironment(
    'GOOGLE_SIGN_IN_ENABLED',
    defaultValue: false,
  );

  static const bool appleSignInConfigured = bool.fromEnvironment(
    'APPLE_SIGN_IN_ENABLED',
    defaultValue: false,
  );

  static const bool fcmConfigured = bool.fromEnvironment(
    'FCM_ENABLED',
    defaultValue: false,
  );

  static const String appVersion = '1.0.0';
}
