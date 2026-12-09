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
