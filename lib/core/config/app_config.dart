import 'app_secrets.dart';

class AppConfig {
  AppConfig._();

  static const String supabaseUrl = AppSecrets.supabaseUrl;

  static const String supabaseAnonKey = AppSecrets.supabaseAnonKey;

  static void validate() {
    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      throw StateError('Supabase configuration is missing.');
    }
  }
}
