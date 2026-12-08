import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class OfflineDeliveryAction {
  final String idempotencyKey;
  final String deliveryId;
  final String status; // 'delivered' | 'not_delivered'
  final String? notDeliveredReason;
  final String proofType; // 'gps' | 'photo'
  final double? proofLat;
  final double? proofLng;
  final String? proofPhotoBase64;
  final int bottlesCollected;
  final int cashCollectedPaise;
  final int clientTimestampMs;
  final int clientClockOffsetMs;

  const OfflineDeliveryAction({
    required this.idempotencyKey,
    required this.deliveryId,
    required this.status,
    this.notDeliveredReason,
    this.proofType = 'gps',
    this.proofLat,
    this.proofLng,
    this.proofPhotoBase64,
    this.bottlesCollected = 0,
    this.cashCollectedPaise = 0,
    required this.clientTimestampMs,
    this.clientClockOffsetMs = 0,
  });

  Map<String, dynamic> toJson() => {
        'idempotencyKey': idempotencyKey,
        'deliveryId': deliveryId,
        'status': status,
        'notDeliveredReason': notDeliveredReason,
        'proofType': proofType,
        'proofLat': proofLat,
        'proofLng': proofLng,
        'proofPhotoBase64': proofPhotoBase64,
        'bottlesCollected': bottlesCollected,
        'cashCollectedPaise': cashCollectedPaise,
        'clientTimestampMs': clientTimestampMs,
        'clientClockOffsetMs': clientClockOffsetMs,
      };

  factory OfflineDeliveryAction.fromJson(Map<String, dynamic> json) {
    return OfflineDeliveryAction(
      idempotencyKey: json['idempotencyKey'] as String,
      deliveryId: json['deliveryId'] as String,
      status: json['status'] as String,
      notDeliveredReason: json['notDeliveredReason'] as String?,
      proofType: (json['proofType'] as String?) ?? 'gps',
      proofLat: (json['proofLat'] as num?)?.toDouble(),
      proofLng: (json['proofLng'] as num?)?.toDouble(),
      proofPhotoBase64: json['proofPhotoBase64'] as String?,
      bottlesCollected: (json['bottlesCollected'] as num?)?.toInt() ?? 0,
      cashCollectedPaise: (json['cashCollectedPaise'] as num?)?.toInt() ?? 0,
      clientTimestampMs: (json['clientTimestampMs'] as num).toInt(),
      clientClockOffsetMs: (json['clientClockOffsetMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Persistent offline action queue & route cache for Rider morning routes.
class OfflineQueueStorage {
  static const String _queueKey = 'rider_offline_queue_v1';
  static const String _routeCacheKey = 'rider_route_cache_v1';

  Future<List<OfflineDeliveryAction>> getPendingActions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_queueKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => OfflineDeliveryAction.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> enqueue(OfflineDeliveryAction action) async {
    final current = await getPendingActions();
    // Deduplicate by deliveryId so the same stop isn't queued twice locally
    final filtered = current.where((a) => a.deliveryId != action.deliveryId).toList();
    filtered.add(action);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_queueKey, jsonEncode(filtered.map((e) => e.toJson()).toList()));
  }

  Future<void> removeByKeys(Set<String> keys) async {
    final current = await getPendingActions();
    final remaining = current.where((a) => !keys.contains(a.idempotencyKey)).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_queueKey, jsonEncode(remaining.map((e) => e.toJson()).toList()));
  }

  Future<void> cacheRouteJson(Map<String, dynamic> routeJson) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_routeCacheKey, jsonEncode(routeJson));
  }

  Future<Map<String, dynamic>?> getCachedRouteJson() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_routeCacheKey);
    if (raw == null || raw.isEmpty) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }
}
