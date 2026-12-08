import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiConfig {
  static const String _prefKey = 'daily_dairy_api_base_url';
  static const String _envBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static String get defaultBaseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
        return Uri.base.origin;
      }
      return 'http://localhost:4000';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      // Uses 127.0.0.1:4000 (works via adb reverse on USB phones);
      // ApiClient automatically falls back to 10.0.2.2 (emulator) if needed.
      return 'http://127.0.0.1:4000';
    }
    return 'http://localhost:4000';
  }

  static Future<String> loadBaseUrl() async {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefKey);
    if (saved != null && saved.trim().isNotEmpty && !saved.contains('10.0.2.2')) {
      return saved.trim();
    }
    return defaultBaseUrl;
  }

  static Future<void> saveBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    final clean = url.trim().replaceAll(RegExp(r'/+$'), '');
    await prefs.setString(_prefKey, clean);
  }
}
