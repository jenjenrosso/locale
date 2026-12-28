/// Uygulama ortam değişkenlerini `--dart-define-from-file=env.json`
/// üzerinden okur. Gizli anahtarlar kaynak kodda tutulmaz.
abstract final class AppConfig {
  static const String appName = 'Locale';

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://ixvulaiiyngavbznvhzi.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Iml4dnVsYWlpeW5nYXZiem52aHppIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY1ODUyMjQsImV4cCI6MjExMjE2MTIyNH0.dZfRpbl9qbgAQ_jSDmHl20fsbqQIXJAVl2usuaOH27E',
  );

  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue:
        '1048587213868-dl7mgbjg07l8p6hd6src9eipm10d7pat.apps.googleusercontent.com',
  );

  static const String appStoreUrl = String.fromEnvironment(
    'APP_STORE_URL',
    defaultValue:
        'https://play.google.com/store/apps/details?id=com.jenjenrosso.locale',
  );

  static const String privacyPolicyUrl = String.fromEnvironment(
    'PRIVACY_POLICY_URL',
    defaultValue: 'https://jenjenrosso.github.io/locale/privacy_policy',
  );

  static const String kvkkUrl = String.fromEnvironment(
    'KVKK_URL',
    defaultValue: 'https://jenjenrosso.github.io/locale/kvkk',
  );

  static const String termsUrl = String.fromEnvironment(
    'TERMS_URL',
    defaultValue: 'https://jenjenrosso.github.io/locale/terms',
  );

  static const String accountDeleteUrl = String.fromEnvironment(
    'ACCOUNT_DELETE_URL',
    defaultValue: 'https://jenjenrosso.github.io/locale/account_delete',
  );

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty &&
      supabaseAnonKey.isNotEmpty &&
      !supabaseUrl.contains('your-project-ref');
}
