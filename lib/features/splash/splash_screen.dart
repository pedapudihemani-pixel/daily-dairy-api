import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class RoyalSplashScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const RoyalSplashScreen({super.key, required this.onFinished});

  @override
  State<RoyalSplashScreen> createState() => _RoyalSplashScreenState();
}

class _RoyalSplashScreenState extends State<RoyalSplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _introCtrl;
  late final AnimationController _ambientCtrl;

  late final Animation<double> _crestScale;
  late final Animation<double> _crestOpacity;
  late final Animation<double> _titleOpacity;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _dividerWidth;
  late final Animation<double> _taglineOpacity;
  late final Animation<double> _progressValue;

  @override
  void initState() {
    super.initState();

    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();

    _crestScale = Tween<double>(begin: 0.55, end: 1.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.0, 0.42, curve: Curves.easeOutBack),
      ),
    );
    _crestOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.0, 0.30, curve: Curves.easeOut),
      ),
    );
    _titleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.28, 0.58, curve: Curves.easeOut),
      ),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.32),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.28, 0.62, curve: Curves.easeOutCubic),
      ),
    );
    _dividerWidth = Tween<double>(begin: 0.0, end: 112.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.46, 0.74, curve: Curves.easeOutCubic),
      ),
    );
    _taglineOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.56, 0.85, curve: Curves.easeOut),
      ),
    );
    _progressValue = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introCtrl,
        curve: const Interval(0.18, 0.96, curve: Curves.easeInOutCubic),
      ),
    );

    _introCtrl.forward().then((_) async {
      await Future.delayed(const Duration(milliseconds: 350));
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _introCtrl.dispose();
    _ambientCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.18),
            radius: 1.2,
            colors: [
              Color(0xFF175943),
              AppColors.primary,
              AppColors.primaryDark,
            ],
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: Listenable.merge([_introCtrl, _ambientCtrl]),
            builder: (context, _) {
              final angle = _ambientCtrl.value * 2 * math.pi;
              final shimmerPos = (_ambientCtrl.value * 2.4) % 2.4 - 0.7;

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Spacer(flex: 3),

                    // Cinematic Royal Crest with Dual Counter-Rotating Ornamental Gold Arcs
                    Opacity(
                      opacity: _crestOpacity.value,
                      child: Transform.scale(
                        scale: _crestScale.value,
                        child: SizedBox(
                          width: 156,
                          height: 156,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CustomPaint(
                                size: const Size(156, 156),
                                painter: _RoyalOrnamentalRingsPainter(
                                  rotation: angle,
                                  goldColor: AppColors.royalGold,
                                ),
                              ),
                              // Royal Medallion with Shimmer Sweep
                              Container(
                                width: 102,
                                height: 102,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF15533E), Color(0xFF09251C)],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  border: Border.all(
                                    color: AppColors.royalGold,
                                    width: 2.2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.royalGold.withValues(alpha: 0.28),
                                      blurRadius: 32,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: ShaderMask(
                                  shaderCallback: (bounds) => LinearGradient(
                                    begin: Alignment(-1.0 + shimmerPos, -1.0),
                                    end: Alignment(0.2 + shimmerPos, 1.0),
                                    colors: const [
                                      AppColors.royalGold,
                                      Color(0xFFFFF4D2),
                                      AppColors.royalGold,
                                    ],
                                    stops: const [0.25, 0.5, 0.75],
                                  ).createShader(bounds),
                                  child: const Icon(
                                    Icons.water_drop_rounded,
                                    color: Colors.white,
                                    size: 46,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Plus Jakarta Sans Royal Wordmark
                    Opacity(
                      opacity: _titleOpacity.value,
                      child: SlideTransition(
                        position: _titleSlide,
                        child: const Text(
                          'DAILY DAIRY',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            color: Colors.white,
                            fontSize: 31,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 5.0,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Expanding Burnished Gold Divider with Center Diamond
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: _dividerWidth.value / 2,
                          height: 1.5,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                AppColors.royalGold.withValues(alpha: 0.0),
                                AppColors.royalGold,
                              ],
                            ),
                          ),
                        ),
                        if (_dividerWidth.value > 12)
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            transform: Matrix4.rotationZ(math.pi / 4),
                            transformAlignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: AppColors.royalGold,
                            ),
                          ),
                        Container(
                          width: _dividerWidth.value / 2,
                          height: 1.5,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                AppColors.royalGold,
                                AppColors.royalGold.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Tagline
                    Opacity(
                      opacity: _taglineOpacity.value,
                      child: const Text(
                        'PURE FARM MILK  •  DELIVERED BY 7 AM',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          color: AppColors.royalGold,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 2.3,
                        ),
                      ),
                    ),
                    const Spacer(flex: 3),

                    // Sleek Animated Gold Progress Bar
                    Opacity(
                      opacity: _crestOpacity.value,
                      child: Column(
                        children: [
                          Container(
                            width: 168,
                            height: 3.5,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: _progressValue.value.clamp(0.05, 1.0),
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [AppColors.royalGold, Color(0xFFFFE7A8)],
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'BENGALURU MORNING DELIVERY',
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              color: Colors.white.withValues(alpha: 0.45),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 2.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _RoyalOrnamentalRingsPainter extends CustomPainter {
  final double rotation;
  final Color goldColor;

  const _RoyalOrnamentalRingsPainter({
    required this.rotation,
    required this.goldColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Outer rotating delicate segmented gold ring
    final outerPaint = Paint()
      ..color = goldColor.withValues(alpha: 0.42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    final outerRect = Rect.fromCircle(center: center, radius: size.width * 0.47);
    for (int i = 0; i < 4; i++) {
      canvas.drawArc(
        outerRect,
        rotation + (i * math.pi / 2),
        math.pi / 3.2,
        false,
        outerPaint,
      );
    }

    // Inner counter-rotating subtle gold ring
    final innerPaint = Paint()
      ..color = goldColor.withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;

    final innerRect = Rect.fromCircle(center: center, radius: size.width * 0.39);
    for (int i = 0; i < 3; i++) {
      canvas.drawArc(
        innerRect,
        -rotation * 1.3 + (i * 2 * math.pi / 3),
        math.pi / 2.6,
        false,
        innerPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RoyalOrnamentalRingsPainter oldDelegate) =>
      oldDelegate.rotation != rotation;
}
