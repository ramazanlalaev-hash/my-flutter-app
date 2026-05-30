import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';
import 'config/theme.dart';
import 'screens/home/home_screen.dart';
import 'screens/onboarding/connect_instagram_screen.dart';
import 'services/device_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1️⃣ Загружаем .env
  await dotenv.load(fileName: '.env');

  // 2️⃣ Инициализируем Supabase
  try {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      anonKey: SupabaseConfig.anonKey,
      debug: false,
    );
    debugPrint('✅ Supabase инициализирован: ${SupabaseConfig.url}');
  } catch (e) {
    debugPrint('❌ Ошибка Supabase: $e');
  }

  // 3️⃣ Статус-бар
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  runApp(
    const ProviderScope(
      child: InstaBotApp(),
    ),
  );
}

class InstaBotApp extends StatelessWidget {
  const InstaBotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'InstaBot',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      home: const _AppEntryPoint(),
    );
  }
}

/// Точка входа — определяет какой экран показать первым
class _AppEntryPoint extends StatefulWidget {
  const _AppEntryPoint();

  @override
  State<_AppEntryPoint> createState() => _AppEntryPointState();
}

class _AppEntryPointState extends State<_AppEntryPoint> {
  bool _isChecking = true;
  bool _hasConnectedInstagram = false;

  @override
  void initState() {
    super.initState();
    _checkInitialState();
  }

  Future<void> _checkInitialState() async {
    try {
      final deviceId = await DeviceService.getDeviceId();
      final supabase = Supabase.instance.client;
      
      // Проверяем есть ли юзер с подключёнными бизнесами
      final users = await supabase
          .from('users')
          .select('id, businesses!inner(id)')
          .eq('device_id', deviceId)
          .maybeSingle();
      
      if (mounted) {
        setState(() {
          _hasConnectedInstagram = users != null;
          _isChecking = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Initial check error: $e');
      if (mounted) {
        setState(() => _isChecking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return _hasConnectedInstagram
        ? const HomeScreen()
        : const ConnectInstagramScreen();
  }
}
