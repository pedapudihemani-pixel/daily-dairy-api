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
      body: Stack(
        children: [
          // Top Royal Emerald Header Backdrop with Bubble Pattern
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 295,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF15533E), AppColors.primary, AppColors.primaryDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: const CustomPaint(
                painter: _RoyalHeroBubblePainter(),
              ),
            ),
          ),

          // Soft Ivory Bubble Pattern on lower canvas
          const Positioned.fill(
            top: 295,
            child: CustomPaint(
              painter: _IvoryBubblePainter(),
            ),
          ),

          // Scrollable Foreground Content
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 28),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Centered Royal Crest & Brand Identity
                      Column(
                        children: [
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.primaryDark,
                              border: Border.all(color: AppColors.royalGold, width: 2),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.royalGold.withValues(alpha: 0.28),
                                  blurRadius: 22,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.water_drop_rounded,
                              color: AppColors.royalGold,
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'DAILY DAIRY',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 3.6,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: AppColors.royalGold.withValues(alpha: 0.45),
                                width: 1,
                              ),
                            ),
                            child: const Text(
                              'PURE FARM MILK  •  DELIVERED BY 7 AM',
                              style: TextStyle(
                                color: AppColors.royalGold,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 26),

                      // Elevated Floating Royal Sign-In Card
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border, width: 1.25),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primaryDark.withValues(alpha: 0.10),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Sign In',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Enter your registered mobile number to access your account',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 20),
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
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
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
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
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
                            const SizedBox(height: 20),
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

                      // Role Quick-Switch Section
                      Row(
                        children: [
                          Expanded(child: Divider(color: AppColors.borderStrong.withValues(alpha: 0.6))),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              'DEMO ACCOUNTS',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.4,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          Expanded(child: Divider(color: AppColors.borderStrong.withValues(alpha: 0.6))),
                        ],
                      ),
                      const SizedBox(height: 12),

                      Column(
                        children: [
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
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleTile((String, String, String, IconData) acc) {
    final selected = _phoneCtrl.text == acc.$2;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
              color: selected ? AppColors.primary : AppColors.royalGoldLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              acc.$4,
              size: 16,
              color: selected ? AppColors.royalGold : AppColors.primary,
            ),
          ),
          const SizedBox(width: 9),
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

class _RoyalHeroBubblePainter extends CustomPainter {
  const _RoyalHeroBubblePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final lightOrb = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.fill;
    final goldOrb = Paint()
      ..color = AppColors.royalGold.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;
    final goldRing = Paint()
      ..color = AppColors.royalGold.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    canvas.drawCircle(Offset(size.width * 0.08, size.height * 0.16), 74, lightOrb);
    canvas.drawCircle(Offset(size.width * 0.16, size.height * 0.34), 34, goldRing);
    canvas.drawCircle(Offset(size.width * 0.92, size.height * 0.20), 62, goldOrb);
    canvas.drawCircle(Offset(size.width * 0.84, size.height * 0.52), 26, lightOrb);
    canvas.drawCircle(Offset(size.width * 0.88, size.height * 0.12), 22, goldRing);
    canvas.drawCircle(Offset(size.width * 0.05, size.height * 0.78), 44, goldOrb);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _IvoryBubblePainter extends CustomPainter {
  const _IvoryBubblePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final emeraldSoft = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.04)
      ..style = PaintingStyle.fill;
    final goldSoft = Paint()
      ..color = AppColors.royalGold.withValues(alpha: 0.09)
      ..style = PaintingStyle.fill;
    final goldRing = Paint()
      ..color = AppColors.royalGold.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    canvas.drawCircle(Offset(size.width * 0.94, size.height * 0.25), 54, goldSoft);
    canvas.drawCircle(Offset(size.width * 0.06, size.height * 0.55), 48, emeraldSoft);
    canvas.drawCircle(Offset(size.width * 0.14, size.height * 0.88), 72, emeraldSoft);
    canvas.drawCircle(Offset(size.width * 0.88, size.height * 0.84), 60, goldSoft);
    canvas.drawCircle(Offset(size.width * 0.82, size.height * 0.92), 34, goldRing);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
