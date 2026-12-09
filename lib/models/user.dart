class UserModel {
  final String id;
  final String phone;
  final String name;
  final String role;
  final String address;
  final double lat;
  final double lng;
  final String deliveryInstructions;
  final String? riderId;
  final int walletBalancePaise;
  final int streakDays;
  final int longestStreak;
  final int emptyBottlesDue;

  const UserModel({
    required this.id,
    required this.phone,
    required this.name,
    required this.role,
    required this.address,
    required this.lat,
    required this.lng,
    required this.deliveryInstructions,
    this.riderId,
    required this.walletBalancePaise,
    required this.streakDays,
    required this.longestStreak,
    required this.emptyBottlesDue,
  });

  factory UserModel.fromJson(Map<String, dynamic> j) => UserModel(
        id: j['id'] as String,
        phone: j['phone'] as String,
        name: j['name'] as String,
        role: j['role'] as String,
        address: (j['address'] as String?) ?? '',
        lat: (j['lat'] as num?)?.toDouble() ?? 12.9716,
        lng: (j['lng'] as num?)?.toDouble() ?? 77.5946,
        deliveryInstructions: (j['deliveryInstructions'] as String?) ?? '',
        riderId: j['riderId'] as String?,
        walletBalancePaise: (j['walletBalancePaise'] as num?)?.toInt() ?? 0,
        streakDays: (j['streakDays'] as num?)?.toInt() ?? 0,
        longestStreak: (j['longestStreak'] as num?)?.toInt() ?? 0,
        emptyBottlesDue: (j['emptyBottlesDue'] as num?)?.toInt() ?? 0,
      );
}
