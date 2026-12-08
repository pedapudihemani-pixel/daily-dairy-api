class UserModel {
  final String id;
  final String phone;
  final String name;
  final String role; // consumer | rider | admin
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

class ProductModel {
  final String id;
  final String name;
  final String unit;
  final int pricePaise;
  final String category;
  final String imageEmoji;
  final String imageUrl;
  final String description;
  final bool isActive;

  const ProductModel({
    required this.id,
    required this.name,
    required this.unit,
    required this.pricePaise,
    required this.category,
    required this.imageEmoji,
    this.imageUrl = '',
    required this.description,
    required this.isActive,
  });

  factory ProductModel.fromJson(Map<String, dynamic> j) => ProductModel(
        id: j['id'] as String,
        name: j['name'] as String,
        unit: j['unit'] as String,
        pricePaise: (j['price_paise'] as num).toInt(),
        category: (j['category'] as String?) ?? 'Milk',
        imageEmoji: (j['image_emoji'] as String?) ?? '🥛',
        imageUrl: (j['image_url'] as String?) ?? '',
        description: (j['description'] as String?) ?? '',
        isActive: (j['is_active'] as num?) == 1 || j['is_active'] == true,
      );
}

class SubscriptionModel {
  final String id;
  final String productId;
  final String productName;
  final String productUnit;
  final String imageEmoji;
  final int pricePaise;
  final int quantity;
  final String frequency;
  final List<int> weekdays;
  final String startDate;
  final String? pauseStart;
  final String? pauseEnd;

  const SubscriptionModel({
    required this.id,
    required this.productId,
    required this.productName,
    required this.productUnit,
    required this.imageEmoji,
    required this.pricePaise,
    required this.quantity,
    required this.frequency,
    required this.weekdays,
    required this.startDate,
    this.pauseStart,
    this.pauseEnd,
  });

  factory SubscriptionModel.fromJson(Map<String, dynamic> j) => SubscriptionModel(
        id: j['id'] as String,
        productId: j['product_id'] as String,
        productName: (j['product_name'] as String?) ?? 'Milk',
        productUnit: (j['product_unit'] as String?) ?? '',
        imageEmoji: (j['image_emoji'] as String?) ?? '🥛',
        pricePaise: (j['price_paise'] as num?)?.toInt() ?? 0,
        quantity: (j['quantity'] as num).toInt(),
        frequency: j['frequency'] as String,
        weekdays: ((j['weekdays'] as List<dynamic>?) ?? [])
            .map((e) => (e as num).toInt())
            .toList(),
        startDate: j['start_date'] as String,
        pauseStart: j['pause_start'] as String?,
        pauseEnd: j['pause_end'] as String?,
      );
}

class CutoffInfo {
  final String istNow;
  final String today;
  final String tomorrow;
  final String dayAfterTomorrow;
  final String cutoffTime;
  final bool afterCutoff;
  final String earliestEditableDate;
  final String message;

  const CutoffInfo({
    required this.istNow,
    required this.today,
    required this.tomorrow,
    required this.dayAfterTomorrow,
    required this.cutoffTime,
    required this.afterCutoff,
    required this.earliestEditableDate,
    required this.message,
  });

  factory CutoffInfo.fromJson(Map<String, dynamic> j) => CutoffInfo(
        istNow: (j['istNow'] as String?) ?? '',
        today: (j['today'] as String?) ?? '',
        tomorrow: (j['tomorrow'] as String?) ?? '',
        dayAfterTomorrow: (j['dayAfterTomorrow'] as String?) ?? '',
        cutoffTime: (j['cutoffTime'] as String?) ?? '20:00',
        afterCutoff: j['afterCutoff'] == true,
        earliestEditableDate: (j['earliestEditableDate'] as String?) ?? '',
        message: (j['message'] as String?) ?? '',
      );
}

class WalletTransactionModel {
  final String id;
  final String type;
  final int amountPaise;
  final int balanceAfterPaise;
  final String description;
  final String createdAt;

  const WalletTransactionModel({
    required this.id,
    required this.type,
    required this.amountPaise,
    required this.balanceAfterPaise,
    required this.description,
    required this.createdAt,
  });

  factory WalletTransactionModel.fromJson(Map<String, dynamic> j) => WalletTransactionModel(
        id: j['id'] as String,
        type: j['type'] as String,
        amountPaise: (j['amount_paise'] as num).toInt(),
        balanceAfterPaise: (j['balance_after_paise'] as num).toInt(),
        description: j['description'] as String,
        createdAt: j['created_at'] as String,
      );
}

class OfferModel {
  final String id;
  final String code;
  final String title;
  final String description;
  final String type;
  final int valuePaise;
  final int minRechargePaise;
  final String eligibility;
  final String startDate;
  final String endDate;
  final int usageLimitPerUser;
  final bool isActive;
  final bool eligible;
  final String? ineligibleReason;
  final int uniqueCustomersUsed;
  final int totalDiscountPaise;

  const OfferModel({
    required this.id,
    required this.code,
    required this.title,
    required this.description,
    required this.type,
    required this.valuePaise,
    required this.minRechargePaise,
    required this.eligibility,
    required this.startDate,
    required this.endDate,
    required this.usageLimitPerUser,
    required this.isActive,
    this.eligible = true,
    this.ineligibleReason,
    this.uniqueCustomersUsed = 0,
    this.totalDiscountPaise = 0,
  });

  factory OfferModel.fromJson(Map<String, dynamic> j) => OfferModel(
        id: j['id'] as String,
        code: j['code'] as String,
        title: j['title'] as String,
        description: (j['description'] as String?) ?? '',
        type: j['type'] as String,
        valuePaise: (j['value_paise'] as num).toInt(),
        minRechargePaise: (j['min_recharge_paise'] as num?)?.toInt() ?? 0,
        eligibility: (j['eligibility'] as String?) ?? 'all',
        startDate: (j['start_date'] as String?) ?? '',
        endDate: (j['end_date'] as String?) ?? '',
        usageLimitPerUser: (j['usage_limit_per_user'] as num?)?.toInt() ?? 1,
        isActive: (j['is_active'] as num?) == 1 || j['is_active'] == true,
        eligible: j['eligible'] != false,
        ineligibleReason: j['ineligibleReason'] as String?,
        uniqueCustomersUsed: (j['unique_customers_used'] as num?)?.toInt() ?? 0,
        totalDiscountPaise: (j['total_discount_paise'] as num?)?.toInt() ?? 0,
      );
}

class DeliveryItemModel {
  final String productId;
  final String name;
  final String unit;
  final int quantity;
  final int pricePaise;

  const DeliveryItemModel({
    required this.productId,
    required this.name,
    required this.unit,
    required this.quantity,
    required this.pricePaise,
  });

  factory DeliveryItemModel.fromJson(Map<String, dynamic> j) => DeliveryItemModel(
        productId: (j['productId'] as String?) ?? '',
        name: (j['name'] as String?) ?? '',
        unit: (j['unit'] as String?) ?? '',
        quantity: (j['quantity'] as num?)?.toInt() ?? 0,
        pricePaise: (j['pricePaise'] as num?)?.toInt() ?? 0,
      );
}

class DeliveryStopModel {
  final String id;
  final String deliveryDate;
  final int stopOrder;
  final String status;
  final String? notDeliveredReason;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final String address;
  final double lat;
  final double lng;
  final String deliveryInstructions;
  final int emptyBottlesDue;
  final List<DeliveryItemModel> items;
  final int totalPaise;
  final int chargedPaise;
  final String? proofTimestampIst;
  final bool isQueuedOffline;

  const DeliveryStopModel({
    required this.id,
    required this.deliveryDate,
    required this.stopOrder,
    required this.status,
    this.notDeliveredReason,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.address,
    required this.lat,
    required this.lng,
    required this.deliveryInstructions,
    required this.emptyBottlesDue,
    required this.items,
    required this.totalPaise,
    required this.chargedPaise,
    this.proofTimestampIst,
    this.isQueuedOffline = false,
  });

  DeliveryStopModel copyWith({
    String? status,
    String? notDeliveredReason,
    bool? isQueuedOffline,
  }) =>
      DeliveryStopModel(
        id: id,
        deliveryDate: deliveryDate,
        stopOrder: stopOrder,
        status: status ?? this.status,
        notDeliveredReason: notDeliveredReason ?? this.notDeliveredReason,
        customerId: customerId,
        customerName: customerName,
        customerPhone: customerPhone,
        address: address,
        lat: lat,
        lng: lng,
        deliveryInstructions: deliveryInstructions,
        emptyBottlesDue: emptyBottlesDue,
        items: items,
        totalPaise: totalPaise,
        chargedPaise: chargedPaise,
        proofTimestampIst: proofTimestampIst,
        isQueuedOffline: isQueuedOffline ?? this.isQueuedOffline,
      );

  factory DeliveryStopModel.fromJson(Map<String, dynamic> j) => DeliveryStopModel(
        id: j['id'] as String,
        deliveryDate: (j['deliveryDate'] as String?) ?? '',
        stopOrder: (j['stopOrder'] as num?)?.toInt() ?? 1,
        status: (j['status'] as String?) ?? 'pending',
        notDeliveredReason: j['notDeliveredReason'] as String?,
        customerId: (j['customerId'] as String?) ?? '',
        customerName: (j['customerName'] as String?) ?? '',
        customerPhone: (j['customerPhone'] as String?) ?? '',
        address: (j['address'] as String?) ?? '',
        lat: (j['lat'] as num?)?.toDouble() ?? 12.9716,
        lng: (j['lng'] as num?)?.toDouble() ?? 77.5946,
        deliveryInstructions: (j['deliveryInstructions'] as String?) ?? '',
        emptyBottlesDue: (j['emptyBottlesDue'] as num?)?.toInt() ?? 0,
        items: ((j['items'] as List<dynamic>?) ?? [])
            .map((e) => DeliveryItemModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        totalPaise: (j['totalPaise'] as num?)?.toInt() ?? 0,
        chargedPaise: (j['chargedPaise'] as num?)?.toInt() ?? 0,
        proofTimestampIst: j['proofTimestampIst'] as String?,
      );
}
