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
