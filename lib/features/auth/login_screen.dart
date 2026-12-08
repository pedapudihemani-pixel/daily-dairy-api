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
  late final TextEditingController _serverCtrl;
  bool _otpSent = false;
  bool _loading = false;
  bool _showServerConfig = false;
  String? _statusMsg;
  String? _errorMsg;

  static const _demoAccounts = [
    ('Consumer (Active)', '9876543210', 'Active sub, ₹850 wallet, 6-day streak', Icons.person),
    ('Consumer (New)', '9876543211', 'No sub yet, eligible for FIRST7 ₹1 milk', Icons.person_add_alt_1),
    ('Rider (Morning Route)', '9000000001', 'Ravi Kumar — Indiranagar / Koramangala', Icons.delivery_dining),
    ('Admin (Operations)', '9999999999', 'Full ops, demand sheet, offers & settings', Icons.admin_panel_settings),
  ];

  @override
  void initState() {
    super.initState();
    _serverCtrl = TextEditingController(text: widget.app.api.baseUrl);
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _serverCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    setState(() {
      _loading = true;
      _errorMsg = null;
      _statusMsg = null;
    });
    try {
      await widget.app.updateServerUrl(_serverCtrl.text);
      final msg = await widget.app.requestOtp(_phoneCtrl.text.trim());
      setState(() {
        _otpSent = true;
        _statusMsg = msg;
      });
    } catch (e) {
      setState(() => _errorMsg = e.toString());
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
      await widget.app.updateServerUrl(_serverCtrl.text);
      await widget.app.verifyOtp(
        phone: _phoneCtrl.text.trim(),
        otp: _otpCtrl.text.trim(),
      );
    } catch (e) {
      setState(() => _errorMsg = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Brand Hero
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.primary, AppColors.primaryDark],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('🥛', style: TextStyle(fontSize: 32)),
                            SizedBox(width: 10),
                            Text(
                              'Daily Dairy',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Farm-fresh morning milk & dairy delivered to Bengaluru homes between 5:00 – 7:00 AM IST.',
                          style: TextStyle(color: Colors.white70, fontSize: 13.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Login Card
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Sign in with Phone & OTP',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Use mock OTP 123456 for any demo account below.',
                          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 16),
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
                            labelText: 'OTP (Mock: 123456)',
                            prefixIcon: Icon(Icons.lock_outline),
                          ),
                        ),
                        if (_statusMsg != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _statusMsg!,
                            style: const TextStyle(color: AppColors.success, fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ],
                        if (_errorMsg != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _errorMsg!,
                            style: const TextStyle(color: AppColors.danger, fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _loading ? null : _sendOtp,
                                child: Text(_otpSent ? 'Resend OTP' : 'Send OTP'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: PrimaryButton(
                                label: 'Sign In',
                                icon: Icons.login,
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

                  // Quick-fill demo roles for reviewers
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Quick-Fill Test Logins',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        for (final acc in _demoAccounts)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () {
                                _phoneCtrl.text = acc.$2;
                                _otpCtrl.text = '123456';
                                setState(() => _errorMsg = null);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceBg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _phoneCtrl.text == acc.$2 ? AppColors.primary : AppColors.border,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(acc.$4, size: 18, color: AppColors.primary),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${acc.$1}  •  ${acc.$2}',
                                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                          ),
                                          Text(
                                            acc.$3,
                                            style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right, size: 18, color: AppColors.textSecondary),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Collapsible Backend URL Switcher
                  TextButton.icon(
                    onPressed: () => setState(() => _showServerConfig = !_showServerConfig),
                    icon: const Icon(Icons.dns_outlined, size: 16),
                    label: Text(_showServerConfig ? 'Hide API Server URL' : 'Backend API URL: ${widget.app.api.baseUrl}'),
                  ),
                  if (_showServerConfig)
                    AppCard(
                      padding: const EdgeInsets.all(12),
                      child: TextField(
                        controller: _serverCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Hosted Backend URL',
                          hintText: 'https://daily-dairy-api.onrender.com',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
