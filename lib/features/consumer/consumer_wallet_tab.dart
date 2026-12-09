import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../../core/services/push_notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/models.dart';
import '../../state/app_controller.dart';
import '../../widgets/app_card.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/info_banner.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/section_header.dart';

class ConsumerWalletTab extends StatefulWidget {
  final AppController app;
  final VoidCallback onRecharged;

  const ConsumerWalletTab({
    super.key,
    required this.app,
    required this.onRecharged,
  });

  @override
  State<ConsumerWalletTab> createState() => _ConsumerWalletTabState();
}

class _ConsumerWalletTabState extends State<ConsumerWalletTab> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _wallet;
  Razorpay? _razorpay;
  String? _pendingMethod;

  bool get _supportsNativeRazorpay =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    if (_supportsNativeRazorpay) {
      _razorpay = Razorpay();
      _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handleRazorpaySuccess);
      _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, _handleRazorpayError);
      _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
    }
    _load();
  }

  @override
  void dispose() {
    _razorpay?.clear();
    super.dispose();
  }

  Future<void> _handleRazorpaySuccess(PaymentSuccessResponse response) async {
    try {
      final verified = await widget.app.api.post('/api/payments/razorpay/verify', {
        'razorpayOrderId': response.orderId,
        'razorpayPaymentId': response.paymentId,
        'razorpaySignature': response.signature,
        'paymentMethod': _pendingMethod ?? 'Razorpay Test',
      });
      if (!mounted) return;
      final credited = (verified['creditedPaise'] as num?)?.toInt() ?? 0;
      final bonus = (verified['bonusPaise'] as num?)?.toInt() ?? 0;
      final msg =
          'Credited ${AppFormatters.rupees(credited)}${bonus > 0 ? ' + ${AppFormatters.rupees(bonus)} offer bonus' : ''} to your Daily Dairy wallet.';
      PushNotificationService.showLocalNotification(
        title: 'Wallet Recharged!',
        body: msg,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Payment verified! $msg')),
      );
      await _load();
      widget.onRecharged();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Verification failed: $e'), backgroundColor: AppColors.danger),
      );
    }
  }

  void _handleRazorpayError(PaymentFailureResponse response) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Payment cancelled or failed: ${response.message ?? response.code}'),
        backgroundColor: AppColors.danger,
      ),
    );
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('External wallet selected: ${response.walletName}')),
    );
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.app.api.get('/api/consumer/wallet');
      if (mounted) setState(() => _wallet = res);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openRazorpayRechargeSheet(List<OfferModel> offers) async {
    int selectedRupees = 2000;
    String? selectedOfferCode = offers.where((o) => o.eligible).isNotEmpty
        ? offers.firstWhere((o) => o.eligible).code
        : null;
    String paymentMethod = 'UPI';
    final upiCtrl = TextEditingController(text: 'success@razorpay');
    final cardNumberCtrl = TextEditingController(text: '4012 0010 3714 1112');
    final cardExpiryCtrl = TextEditingController(text: '12/29');
    final cardCvvCtrl = TextEditingController(text: '123');
    Map<String, dynamic>? preview;
    String? previewErr;
    bool processing = false;

    Future<void> refreshPreview(StateSetter setModalState) async {
      if (selectedOfferCode == null) {
        setModalState(() {
          preview = null;
          previewErr = null;
        });
        return;
      }
      try {
        final res = await widget.app.api.post('/api/payments/preview-offer', {
          'amountPaise': selectedRupees * 100,
          'offerCode': selectedOfferCode,
        });
        setModalState(() {
          preview = res;
          previewErr = null;
        });
      } catch (e) {
        setModalState(() {
          preview = null;
          previewErr = e.toString();
        });
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final bonusPaise = (preview?['bonusPaise'] as num?)?.toInt() ?? 0;
          final totalCreditPaise = selectedRupees * 100 + bonusPaise;

          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.account_balance_wallet_outlined, color: AppColors.primary),
                      SizedBox(width: 8),
                      Text('Recharge Wallet', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text('Select Amount', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [500, 1000, 1500, 2000, 3000].map((amt) {
                      return ChoiceChip(
                        label: Text('₹$amt'),
                        selected: selectedRupees == amt,
                        onSelected: (_) {
                          setModalState(() => selectedRupees = amt);
                          refreshPreview(setModalState);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),

                  if (offers.isNotEmpty) ...[
                    const Text('Apply Offer (Server-Calculated)', style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          label: const Text('No Offer'),
                          selected: selectedOfferCode == null,
                          onSelected: (_) {
                            setModalState(() {
                              selectedOfferCode = null;
                              preview = null;
                              previewErr = null;
                            });
                          },
                        ),
                        ...offers.map((o) => ChoiceChip(
                              label: Text('${o.code} (+${AppFormatters.rupees(o.valuePaise)})'),
                              selected: selectedOfferCode == o.code,
                              onSelected: o.eligible
                                  ? (_) {
                                      setModalState(() => selectedOfferCode = o.code);
                                      refreshPreview(setModalState);
                                    }
                                  : null,
                            )),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],

                  if (preview != null && bonusPaise > 0)
                    InfoBanner.success(
                      title: 'Saving Applied: +${AppFormatters.rupees(bonusPaise)} Bonus',
                      message: 'You pay ₹$selectedRupees and receive ${AppFormatters.rupees(totalCreditPaise)} in your wallet!',
                    )
                  else if (previewErr != null)
                    InfoBanner.warning(title: 'Offer Requirement', message: previewErr!),

                  const SizedBox(height: 14),
                  const Text('Payment Method', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'UPI', label: Text('UPI')),
                      ButtonSegment(value: 'Card', label: Text('Card')),
                    ],
                    selected: {paymentMethod},
                    onSelectionChanged: (s) => setModalState(() => paymentMethod = s.first),
                  ),
                  const SizedBox(height: 12),

                  if (paymentMethod == 'UPI')
                    TextField(
                      controller: upiCtrl,
                      decoration: InputDecoration(
                        labelText: 'Test UPI ID',
                        prefixIcon: const Icon(Icons.account_balance_outlined, size: 19),
                        suffixIcon: IconButton(
                          tooltip: 'Copy UPI ID',
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: upiCtrl.text.trim()));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Copied test UPI ID')),
                            );
                          },
                        ),
                      ),
                    )
                  else ...[
                    TextField(
                      controller: cardNumberCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Test Card Number',
                        prefixIcon: const Icon(Icons.credit_card_outlined, size: 19),
                        suffixIcon: IconButton(
                          tooltip: 'Copy Card Number',
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: cardNumberCtrl.text.replaceAll(' ', '')));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Copied test card number')),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: cardExpiryCtrl,
                            decoration: const InputDecoration(labelText: 'Expiry (MM/YY)'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: cardCvvCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'CVV'),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),

                  PrimaryButton(
                    label: 'Pay ₹$selectedRupees via Razorpay',
                    icon: Icons.verified_user_outlined,
                    loading: processing,
                    onPressed: () async {
                      setModalState(() => processing = true);
                      final methodLabel = paymentMethod == 'UPI'
                          ? 'UPI (${upiCtrl.text.trim()})'
                          : 'Card (${cardNumberCtrl.text.trim()})';
                      try {
                        final order = await widget.app.api.post('/api/payments/razorpay/order', {
                          'amountPaise': selectedRupees * 100,
                          if (selectedOfferCode != null && previewErr == null) 'offerCode': selectedOfferCode,
                        });

                        final mode = order['mode'] as String?;
                        _pendingMethod = methodLabel;

                        if (mode == 'razorpay_test_live' && _razorpay != null) {
                          if (ctx.mounted) Navigator.pop(ctx);
                          final user = widget.app.currentUser;
                          _razorpay!.open({
                            'key': order['razorpayKeyId'],
                            'amount': order['amountPaise'],
                            'order_id': order['razorpayOrderId'],
                            'name': 'Daily Dairy',
                            'description': 'Prepaid Milk Wallet Recharge',
                            'remember_customer': false,
                            'send_sms_hash': false,
                            'method': {
                              'upi': true,
                              'card': true,
                              'netbanking': false,
                              'wallet': false,
                              'emi': false,
                              'paylater': false,
                            },
                            'prefill': {
                              'contact': user?.phone ?? '9876543210',
                              'email': '${user?.phone ?? 'customer'}@dailydairy.test',
                            },
                            'theme': {'color': '#0F3D2E'},
                          });
                          return;
                        }

                        final verified = await widget.app.api.post('/api/payments/razorpay/test-complete', {
                          'razorpayOrderId': order['razorpayOrderId'],
                          'paymentMethod': methodLabel,
                        });
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        final credited = (verified['creditedPaise'] as num?)?.toInt() ?? 0;
                        final bonus = (verified['bonusPaise'] as num?)?.toInt() ?? 0;
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Payment verified! Credited ${AppFormatters.rupees(credited)}${bonus > 0 ? ' + ${AppFormatters.rupees(bonus)} offer bonus' : ''}.',
                            ),
                          ),
                        );
                        await _load();
                        widget.onRecharged();
                      } catch (e) {
                        setModalState(() => processing = false);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: processing
                        ? null
                        : () async {
                            setModalState(() => processing = true);
                            final methodLabel = paymentMethod == 'UPI'
                                ? 'UPI (${upiCtrl.text.trim()})'
                                : 'Card (${cardNumberCtrl.text.trim()})';
                            try {
                              final order = await widget.app.api.post('/api/payments/razorpay/order', {
                                'amountPaise': selectedRupees * 100,
                                if (selectedOfferCode != null && previewErr == null) 'offerCode': selectedOfferCode,
                              });
                              final verified = await widget.app.api.post('/api/payments/razorpay/test-complete', {
                                'razorpayOrderId': order['razorpayOrderId'],
                                'paymentMethod': methodLabel,
                              });
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              final credited = (verified['creditedPaise'] as num?)?.toInt() ?? 0;
                              final bonus = (verified['bonusPaise'] as num?)?.toInt() ?? 0;
                              if (!mounted) return;
                              final msg =
                                  'Credited ${AppFormatters.rupees(credited)}${bonus > 0 ? ' + ${AppFormatters.rupees(bonus)} offer bonus' : ''} to your Daily Dairy wallet.';
                              PushNotificationService.showLocalNotification(
                                title: 'Wallet Recharged!',
                                body: msg,
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Test payment verified! $msg')),
                              );
                              await _load();
                              widget.onRecharged();
                            } catch (e) {
                              setModalState(() => processing = false);
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
                              );
                            }
                          },
                    icon: const Icon(Icons.bolt_rounded, size: 18),
                    label: Text('Instant Test Pay ₹$selectedRupees (No OTP)'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return EmptyStateView(
        icon: Icons.account_balance_wallet_outlined,
        title: 'Failed to load wallet',
        message: _error!,
        actionLabel: 'Retry',
        onAction: _load,
      );
    }

    final balancePaise = (_wallet!['balancePaise'] as num?)?.toInt() ?? 0;
    final lowBalance = _wallet!['lowBalanceWarning'] == true;
    final daysCovered = _wallet!['daysCovered'];
    final txs = ((_wallet!['transactions'] as List<dynamic>?) ?? [])
        .map((e) => WalletTransactionModel.fromJson(e as Map<String, dynamic>))
        .toList();
    final offers = ((_wallet!['rechargeOffers'] as List<dynamic>?) ?? [])
        .map((e) => OfferModel.fromJson(e as Map<String, dynamic>))
        .toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Royal Balance Hero Card
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF154E3B), AppColors.primary, AppColors.primaryDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.royalGold.withValues(alpha: 0.6),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.22),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'PREPAID WALLET',
                      style: TextStyle(
                        color: AppColors.royalGold,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.8,
                      ),
                    ),
                    Icon(Icons.workspace_premium, color: AppColors.royalGold, size: 20),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  AppFormatters.rupees(balancePaise),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
                if (daysCovered != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Covers ~$daysCovered days of your current subscription',
                    style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                  ),
                ],
                const SizedBox(height: 18),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.royalGold,
                    foregroundColor: AppColors.primaryDark,
                  ),
                  onPressed: () => _openRazorpayRechargeSheet(offers),
                  icon: const Icon(Icons.add_circle_outline),
                  label: const Text('Recharge Wallet'),
                ),
              ],
            ),
          ),

          if (lowBalance) ...[
            const SizedBox(height: 12),
            InfoBanner.danger(
              title: 'Low Balance Warning',
              message: (_wallet!['warningMessage'] as String?) ?? 'Balance covers fewer than 2 days.',
            ),
          ],

          const SizedBox(height: 20),
          const SectionHeader(title: 'Wallet Statement'),
          const SizedBox(height: 10),

          if (txs.isEmpty)
            const AppCard(
              child: EmptyStateView(
                icon: Icons.receipt_long_outlined,
                title: 'No transactions yet',
                message: 'Recharge your wallet to get started.',
              ),
            )
          else
            for (final tx in txs)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.all(13),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: tx.amountPaise >= 0 ? AppColors.successBg : AppColors.dangerBg,
                        child: Icon(
                          tx.amountPaise >= 0 ? Icons.arrow_downward : Icons.arrow_upward,
                          size: 18,
                          color: tx.amountPaise >= 0 ? AppColors.success : AppColors.danger,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(tx.description, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                            const SizedBox(height: 2),
                            Text(
                              '${tx.createdAt} • Bal: ${AppFormatters.rupees(tx.balanceAfterPaise)}',
                              style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        AppFormatters.rupees(tx.amountPaise, showSign: true),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: tx.amountPaise >= 0 ? AppColors.success : AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
