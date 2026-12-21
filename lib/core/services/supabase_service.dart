import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';

/// Main entry point for Supabase.
class SupabaseService {
  SupabaseService._();

  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;

    AppConfig.validate();

    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
    );

    _initialized = true;
  }

  static SupabaseClient get client => Supabase.instance.client;

  /// Converts database errors into readable exceptions.
  static Future<T> guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (e) {
      throw Exception(e.message);
    }
  }
}
