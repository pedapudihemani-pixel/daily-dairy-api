import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../state/app_controller.dart';
import '../../widgets/app_card.dart';
import '../../widgets/primary_button.dart';

class LoginScreen extends StatefulWidget {
  final AppController app;

  const LoginScreen({super.key, required this.app});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneCtrl = TextEditingController(text: '9876543210');
  final _otpCtrl = TextEditingController(text: '123456');
  bool _otpSent = false;
  bool _loading = false;
  String? _statusMsg;
  String? _errorMsg;

  static const _demoAccounts = [
    ('Consumer', '9876543210', 'Active subscription', Icons.person_outline),
    ('New User', '9876543211', 'First-time subscriber', Icons.person_add_outlined),
    ('Rider', '9000000001', 'Morning route', Icons.delivery_dining_outlined),
    ('Admin', '9999999999', 'Operations panel', Icons.admin_panel_settings_outlined),
  ];

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _openServerSettings() async {
    final ctrl = TextEditingController(text: widget.app.api.baseUrl);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Server Endpoint'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'API Base URL',
            hintText: 'http://localhost:4000',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != null && saved.isNotEmpty) {
      await widget.app.updateServerUrl(saved);
      if (mounted) setState(() => _errorMsg = null);
    }
  }

  Future<void> _sendOtp() async {
    setState(() {
      _loading = true;
      _errorMsg = null;
      _statusMsg = null;
    });
    try {
      await widget.app.requestOtp(_phoneCtrl.text.trim());
      if (mounted) {
        setState(() {
          _otpSent = true;
          _statusMsg = 'OTP sent to +91 ${_phoneCtrl.text.trim()}';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _errorMsg = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyAndSignIn() async {
    setState(() {
      _loading = true;
      _errorMsg = null;
    });
    try {
      await widget.app.verifyOtp(
        phone: _phoneCtrl.text.trim(),
        otp: _otpCtrl.text.trim(),
      );
    } catch (e) {
      if (mounted) setState(() => _errorMsg = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Royal Brand Header
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF154E3B), AppColors.primary, AppColors.primaryDark],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: AppColors.royalGold.withValues(alpha: 0.55),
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
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.primaryDark,
                                border: Border.all(color: AppColors.royalGold, width: 1.6),
                              ),
                              child: const Icon(Icons.water_drop_rounded, color: AppColors.royalGold, size: 26),
                            ),
                            const SizedBox(width: 14),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'DAILY DAIRY',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 2.2,
                                    ),
                                  ),
                                  SizedBox(height: 3),
                                  Text(
                                    'FARM FRESH  •  DELIVERED BY 7 AM',
                                    style: TextStyle(
                                      color: AppColors.royalGold,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Sign-In Form Card
                      AppCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Sign In',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: _phoneCtrl,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'Phone Number',
                                prefixText: '+91 ',
                                prefixIcon: Icon(Icons.phone_outlined),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _otpCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'OTP',
                                prefixIcon: Icon(Icons.lock_outline),
                              ),
                            ),
                            if (_statusMsg != null) ...[
                              const SizedBox(height: 10),
                              Text(
                                _statusMsg!,
                                style: const TextStyle(
                                  color: AppColors.success,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            if (_errorMsg != null) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.dangerBg,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  _errorMsg!,
                                  style: const TextStyle(
                                    color: AppColors.danger,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: _loading ? null : _sendOtp,
                                    child: Text(_otpSent ? 'Resend' : 'Get OTP'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 2,
                                  child: PrimaryButton(
                                    label: 'Continue',
                                    icon: Icons.arrow_forward_rounded,
                                    loading: _loading,
                                    onPressed: _verifyAndSignIn,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Compact Role Switcher Grid
                      const Padding(
                        padding: EdgeInsets.only(left: 4, bottom: 8),
                        child: Text(
                          'Quick Demo Access',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 2.35,
                        children: [
                          for (final acc in _demoAccounts)
                            AppCard(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              borderColor: _phoneCtrl.text == acc.$2 ? AppColors.primary : AppColors.border,
                              color: _phoneCtrl.text == acc.$2 ? AppColors.primaryLight : Colors.white,
                              onTap: () {
                                _phoneCtrl.text = acc.$2;
                                _otpCtrl.text = '123456';
                                setState(() => _errorMsg = null);
                              },
                              child: Row(
                                children: [
                                  Icon(acc.$4, size: 18, color: AppColors.primary),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          acc.$1,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                        ),
                                        Text(
                                          acc.$3,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                tooltip: 'Server Settings',
                icon: const Icon(Icons.settings_outlined, color: AppColors.textSecondary),
                onPressed: _openServerSettings,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
