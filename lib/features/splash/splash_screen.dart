import 'dart:math' as math;

import 'package:flutter/material.dart';




const Color _gold = Color(0xFFC9A24A);
const Color _goldLight = Color(0xFFE8C46A);
const Color _green = Color(0xFF0B3D2C);
const Color _cream = Color(0xFFF4EFE2);

class SplashScreen extends StatefulWidget {
  final VoidCallback? onFinished;

  const SplashScreen({super.key, this.onFinished});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const double _total = 3.0; // seconds

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  );
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  Animation<double> _iv(double a, double b, [Curve curve = Curves.easeOut]) {
    return CurvedAnimation(
      parent: _c,
      curve: Interval((a / _total).clamp(0.0, 1.0), (b / _total).clamp(0.0, 1.0), curve: curve),
    );
  }

  late final Animation<double> _logoIn = _iv(0.05, 0.55);
  late final Animation<double> _draw = _iv(0.15, 0.90);
  late final Animation<double> _fill = _iv(0.60, 1.45, Curves.easeInOut);
  late final Animation<double> _cap = _iv(0.75, 1.05);
  late final Animation<double> _title = _iv(1.10, 1.65);
  late final Animation<double> _rule = _iv(1.35, 1.80);
  late final Animation<double> _tag = _iv(1.50, 2.00);
  late final Animation<double> _barIn = _iv(1.55, 1.85);
  late final Animation<double> _bar = _iv(1.65, 2.95, Curves.easeInOut);
  late final Animation<double> _foot = _iv(1.75, 2.15);
  late final Animation<double> _bub = _iv(0.90, 1.30);

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      if (mounted) widget.onFinished?.call();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    _loop.dispose();
    super.dispose();
  }

  Widget _reveal(Animation<double> a, Widget child, {double dy = 10}) {
    return AnimatedBuilder(
      animation: a,
      builder: (_, _) => Opacity(
        opacity: a.value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, dy * (1 - a.value)),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _green,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _c.forward(from: 0), // tap to replay (remove in production)
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.2),
              radius: 1.0,
              colors: [Color(0xFF136149), Color(0xFF062A1F)],
            ),
          ),
          child: Stack(
            children: [
              // floating gold sparkles
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_c, _loop]),
                  builder: (_, _) => CustomPaint(
                    painter: _SparklePainter(_loop.value, _bub.value),
                  ),
                ),
              ),
              Positioned.fill(
                child: SafeArea(
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Spacer(flex: 5),
                    // bottle logo
                    AnimatedBuilder(
                      animation: Listenable.merge([_c, _loop]),
                      builder: (_, _) => Opacity(
                        opacity: _logoIn.value.clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: Offset(0, 14 * (1 - _logoIn.value)),
                          child: SizedBox(
                            width: 90,
                            height: 126,
                            child: CustomPaint(
                              painter: _BottlePainter(
                                draw: _draw.value,
                                fill: _fill.value,
                                cap: _cap.value,
                                phase: (_loop.value * 2) % 1.0,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 34),
                    // title
                    _reveal(
                      _title,
                      const Text(
                        'DAILY DAIRY',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          letterSpacing: 4.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // gold line with diamond
                    AnimatedBuilder(
                      animation: _rule,
                      builder: (_, _) {
                        final v = _rule.value;
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(width: 55 * v, height: 1, color: _gold),
                            const SizedBox(width: 6),
                            Opacity(
                              opacity: v.clamp(0.0, 1.0),
                              child: Transform.rotate(
                                angle: math.pi / 4,
                                child: Container(
                                  width: 5,
                                  height: 5,
                                  color: _gold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(width: 55 * v, height: 1, color: _gold),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    // tagline
                    _reveal(
                      _tag,
                      const Text(
                        'PURE FARM MILK  •  DELIVERED BY 7 AM',
                        style: TextStyle(
                          color: _gold,
                          fontSize: 9,
                          letterSpacing: 1.6,
                        ),
                      ),
                    ),
                    const Spacer(flex: 5),
                    // loader
                    AnimatedBuilder(
                      animation: Listenable.merge([_barIn, _bar]),
                      builder: (_, _) => Opacity(
                        opacity: _barIn.value.clamp(0.0, 1.0),
                        child: Container(
                          width: 120,
                          height: 2,
                          color: Colors.white24,
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: _bar.value.clamp(0.0, 1.0),
                            child: Container(color: const Color(0xFFE8D08A)),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _reveal(
                      _foot,
                      const Text(
                        'FRESH  ·  PURE  ·  DAILY',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 8,
                          letterSpacing: 1.8,
                        ),
                      ),
                      dy: 0,
                    ),
                    const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottlePainter extends CustomPainter {
  final double draw;
  final double fill;
  final double cap;
  final double phase;

  _BottlePainter({
    required this.draw,
    required this.fill,
    required this.cap,
    required this.phase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 80, size.height / 112);

    final body = Path()
      ..moveTo(32, 14)
      ..lineTo(32, 30)
      ..cubicTo(32, 38, 18, 40, 18, 52)
      ..lineTo(18, 98)
      ..quadraticBezierTo(18, 104, 24, 104)
      ..lineTo(56, 104)
      ..quadraticBezierTo(62, 104, 62, 98)
      ..lineTo(62, 52)
      ..cubicTo(62, 40, 48, 38, 48, 30)
      ..lineTo(48, 14)
      ..close();

    // milk with moving wave
    canvas.save();
    canvas.clipPath(body);
    final y = 114 - 58 * fill;
    final wave = Path()..moveTo(0, y);
    for (double x = 0; x <= 80; x += 2) {
      wave.lineTo(x, y + math.sin((x / 40 + phase) * 2 * math.pi) * 2.5);
    }
    wave
      ..lineTo(80, 112)
      ..lineTo(0, 112)
      ..close();
    canvas.drawPath(wave, Paint()..color = _cream);
    canvas.restore();

    // milk drop in the middle
    final drop = Path()
      ..moveTo(40, 66)
      ..cubicTo(40, 66, 33, 75, 33, 80)
      ..arcToPoint(const Offset(47, 80),
          radius: const Radius.circular(7), clockwise: false)
      ..cubicTo(47, 75, 40, 66, 40, 66)
      ..close();
    canvas.drawPath(
      drop,
      Paint()..color = const Color.fromRGBO(11, 61, 44, 0.85),
    );

    // gold outline drawing itself
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = _gold
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    for (final m in body.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * draw), stroke);
    }

    // cap
    canvas.save();
    canvas.translate(0, -10 * (1 - cap));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(29, 5, 22, 9),
        const Radius.circular(2),
      ),
      Paint()..color = _goldLight.withAlpha((cap.clamp(0.0, 1.0) * 255).round()),
    );
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BottlePainter old) => true;
}

class _SparklePainter extends CustomPainter {
  final double t;
  final double fade;

  _SparklePainter(this.t, this.fade);

  static const List<List<double>> _p = [
    [0.30, 0.46, 0.00],
    [0.68, 0.42, 0.25],
    [0.22, 0.34, 0.50],
    [0.76, 0.30, 0.75],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in _p) {
      final k = (t + p[2]) % 1.0;
      final o = (k < 0.2 ? k / 0.2 * 0.7 : 0.7 * (1 - (k - 0.2) / 0.8)) * fade;
      canvas.save();
      canvas.translate(size.width * p[0], size.height * p[1] - 60 * k);
      canvas.rotate(math.pi / 4);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: 4, height: 4),
        Paint()..color = Color.fromRGBO(201, 162, 74, o.clamp(0.0, 1.0)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SparklePainter old) => true;
}