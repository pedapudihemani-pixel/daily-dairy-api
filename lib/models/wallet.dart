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
