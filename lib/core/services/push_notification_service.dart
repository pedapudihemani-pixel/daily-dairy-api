import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../network/api_client.dart';
import '../theme/app_colors.dart';

const String _channelId = 'daily_dairy_updates';
const String _channelName = 'Daily Dairy Updates';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
}

class PushNotificationService {
  static bool _initialized = false;
  static final FlutterLocalNotificationsPlugin _localPlugin =
      FlutterLocalNotificationsPlugin();
  static GlobalKey<ScaffoldMessengerState>? _messengerKey;

  static Future<void> initialize({
    required GlobalKey<ScaffoldMessengerState> messengerKey,
  }) async {
    _messengerKey = messengerKey;
    if (_initialized) return;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;

    try {
      // Create high-importance Android notification channel for heads-up banners
      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _localPlugin.initialize(initSettings);

      const channel = AndroidNotificationChannel(
        _channelId,
        _channelName,
        description: 'Order delivery, wallet recharge, and offer alerts',
        importance: Importance.max,
        playSound: true,
      );
      await _localPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);

      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      // Show real heads-up Android notification even while app is open in foreground
      FirebaseMessaging.onMessage.listen((RemoteMessage msg) {
        final title = msg.notification?.title ?? 'Daily Dairy';
        final body = msg.notification?.body ?? '';
        showLocalNotification(title: title, body: body);
      });

      _initialized = true;
    } catch (e) {
      debugPrint('[push] Firebase init skipped: $e');
    }
  }

  static Future<void> showLocalNotification({
    required String title,
    required String body,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _localPlugin.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            importance: Importance.max,
            priority: Priority.high,
            color: AppColors.primary,
            playSound: true,
          ),
        ),
      );
    } catch (e) {
      debugPrint('[push] Local notification failed: $e');
      _messengerKey?.currentState?.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.primary,
          content: Text('$title — $body'),
        ),
      );
    }
  }

  static Future<void> registerDeviceToken(ApiClient api) async {
    if (!_initialized || api.token == null) return;
    try {
      final messaging = FirebaseMessaging.instance;
      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await api.post('/api/auth/fcm-token', {'fcmToken': token});
      }
      messaging.onTokenRefresh.listen((newToken) {
        if (api.token != null && newToken.isNotEmpty) {
          api
              .post('/api/auth/fcm-token', {'fcmToken': newToken})
              .catchError((_) => <String, dynamic>{});
        }
      });
    } catch (e) {
      debugPrint('[push] Token registration failed: $e');
    }
  }
}
