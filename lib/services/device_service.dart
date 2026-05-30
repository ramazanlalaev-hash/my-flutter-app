import 'package:device_info_plus/device_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';

class DeviceService {
  static const String _deviceIdKey = 'device_id';
  static String? _cachedDeviceId;

  /// Получить уникальный device_id для анонимного юзера
  static Future<String> getDeviceId() async {
    if (_cachedDeviceId != null) return _cachedDeviceId!;

    final prefs = await SharedPreferences.getInstance();
    
    String? deviceId = prefs.getString(_deviceIdKey);
    if (deviceId != null && deviceId.isNotEmpty) {
      _cachedDeviceId = deviceId;
      return deviceId;
    }

    final deviceInfo = DeviceInfoPlugin();
    String generatedId;

    try {
      if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        generatedId = 'ios_${iosInfo.identifierForVendor ?? DateTime.now().millisecondsSinceEpoch}';
      } else if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        generatedId = 'android_${androidInfo.id}';
      } else {
        generatedId = 'unknown_${DateTime.now().millisecondsSinceEpoch}';
      }
    } catch (e) {
      generatedId = 'fallback_${DateTime.now().millisecondsSinceEpoch}';
    }

    await prefs.setString(_deviceIdKey, generatedId);
    _cachedDeviceId = generatedId;
    
    return generatedId;
  }

  static Future<void> resetDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_deviceIdKey);
    _cachedDeviceId = null;
  }
}
