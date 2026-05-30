import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Конфигурация Supabase из .env
class SupabaseConfig {
  static String get url {
    final value = dotenv.env['SUPABASE_URL'];
    if (value == null || value.isEmpty) {
      throw Exception('SUPABASE_URL не найден в .env');
    }
    return value;
  }

  static String get anonKey {
    // Поддержка и старого, и нового имени ключа
    final value = dotenv.env['SUPABASE_PUBLISHABLE_KEY'] 
               ?? dotenv.env['SUPABASE_ANON_KEY'];
    if (value == null || value.isEmpty) {
      throw Exception('SUPABASE_PUBLISHABLE_KEY не найден в .env');
    }
    return value;
  }
}
