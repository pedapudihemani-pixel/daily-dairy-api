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
  bool _obscureOtp = true;
  String? _statusMsg;
  String? _errorMsg;

  static const _demoAccounts = [
    ('Consumer', '9876543210', 'Active plan', Icons.person_outline_rounded),
    ('New User', '9876543211', 'Trial offer', Icons.person_add_alt_1_outlined),
    ('Rider', '9000000001', 'Morning route', Icons.delivery_dining_outlined),
  ];

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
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
          _statusMsg = 'Verification code sent to +91 ${_phoneCtrl.text.trim()}';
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
      backgroundColor: AppColors.surfaceBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Clean Minimal Brand Mark
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(AppTheme.radius),
                        ),
                        child: const Icon(
                          Icons.water_drop_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Daily Dairy',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'Fresh milk & dairy delivered by 7:00 AM',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Crisp White Sign-In Card
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Sign in to continue',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Manage your daily milk subscription or morning route',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Mobile Number',
                            prefixText: '+91 ',
                            prefixIcon: Icon(Icons.phone_outlined, size: 20),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _otpCtrl,
                          keyboardType: TextInputType.number,
                          obscureText: _obscureOtp,
                          decoration: InputDecoration(
                            labelText: 'One-Time Password',
                            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                            suffixIcon: IconButton(
                              tooltip: _obscureOtp ? 'Show OTP' : 'Hide OTP',
                              icon: Icon(
                                _obscureOtp
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 20,
                                color: AppColors.textSecondary,
                              ),
                              onPressed: () => setState(() => _obscureOtp = !_obscureOtp),
                            ),
                          ),
                        ),
                        if (_statusMsg != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: AppColors.successBg,
                              borderRadius: BorderRadius.circular(AppTheme.radius),
                            ),
                            child: Text(
                              _statusMsg!,
                              style: const TextStyle(
                                color: AppColors.success,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        if (_errorMsg != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: AppColors.dangerBg,
                              borderRadius: BorderRadius.circular(AppTheme.radius),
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
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              flex: 4,
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                ),
                                onPressed: _loading ? null : _sendOtp,
                                child: Text(
                                  _otpSent ? 'Resend' : 'Get OTP',
                                  maxLines: 1,
                                  softWrap: false,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 6,
                              child: PrimaryButton(
                                label: 'Sign In',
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

                  const SizedBox(height: 22),

                  const Padding(
                    padding: EdgeInsets.only(left: 2, bottom: 10),
                    child: Text(
                      'QUICK TEST LOGINS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(child: _buildRoleTile(_demoAccounts[0])),
                      const SizedBox(width: 10),
                      Expanded(child: _buildRoleTile(_demoAccounts[1])),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _buildRoleTile(_demoAccounts[2]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoleTile((String, String, String, IconData) acc) {
    final selected = _phoneCtrl.text == acc.$2;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      borderColor: selected ? AppColors.primary : AppColors.border,
      color: selected ? AppColors.primaryLight : Colors.white,
      onTap: () {
        _phoneCtrl.text = acc.$2;
        _otpCtrl.text = '123456';
        setState(() => _errorMsg = null);
      },
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : AppColors.surfaceBg,
              borderRadius: BorderRadius.circular(AppTheme.radius),
            ),
            child: Icon(
              acc.$4,
              size: 16,
              color: selected ? Colors.white : AppColors.primary,
            ),
          ),
          const SizedBox(width: 10),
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
    );
  }
}
