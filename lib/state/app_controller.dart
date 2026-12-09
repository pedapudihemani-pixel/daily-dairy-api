import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/api_config.dart';
import '../core/network/api_client.dart';
import '../core/services/push_notification_service.dart';
import '../models/models.dart';

class AppController extends ChangeNotifier {
  static const String _tokenPrefKey = 'daily_dairy_auth_token';

  late final ApiClient api;
  UserModel? currentUser;
  bool initializing = true;
  String? errorMessage;

  AppController() {
    api = ApiClient(baseUrl: ApiConfig.defaultBaseUrl);
  }

  bool get isAuthenticated => currentUser != null && api.token != null;

  Future<void> init() async {
    initializing = true;
    notifyListeners();

    try {
      final baseUrl = await ApiConfig.loadBaseUrl();
      api.setBaseUrl(baseUrl);

      final prefs = await SharedPreferences.getInstance();
      final savedToken = prefs.getString(_tokenPrefKey);
      if (savedToken != null && savedToken.isNotEmpty) {
        api.setToken(savedToken);
        final res = await api.get('/api/auth/me');
        currentUser = UserModel.fromJson(res['user'] as Map<String, dynamic>);
        PushNotificationService.registerDeviceToken(api);
      }
    } catch (_) {
      // Clear stale token if backend unreachable or token invalid
      currentUser = null;
      api.setToken(null);
    } finally {
      initializing = false;
      notifyListeners();
    }
  }

  Future<void> updateServerUrl(String url) async {
    await ApiConfig.saveBaseUrl(url);
    api.setBaseUrl(url);
    notifyListeners();
  }

  Future<String> requestOtp(String phone) async {
    final res = await api.post('/api/auth/request-otp', {'phone': phone});
    return (res['message'] as String?) ?? 'OTP sent';
  }

  Future<void> verifyOtp({
    required String phone,
    required String otp,
    String? name,
  }) async {
    final res = await api.post('/api/auth/verify-otp', {
      'phone': phone,
      'otp': otp,
      if (name != null && name.isNotEmpty) 'name': name,
    });

    final token = res['token'] as String;
    api.setToken(token);
    currentUser = UserModel.fromJson(res['user'] as Map<String, dynamic>);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenPrefKey, token);
    PushNotificationService.registerDeviceToken(api);
    notifyListeners();
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenPrefKey);
    api.setToken(null);
    currentUser = null;
    notifyListeners();
  }
}
