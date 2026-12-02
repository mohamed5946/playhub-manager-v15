/// شعار التطبيق: دراع لعب (Gamepad) نيون أخضر مرسوم بالكود —
/// بدون أي مربع أو مستطيل أو حاوية حوله. توهّج أخضر Apple #30D158.
/// اللودر: نفس الدراع يدور دورانًا مسطّحًا ثنائي الأبعاد (rotateZ حول
/// مركزه، مثل المروحة) — لا انقلاب ثلاثي الأبعاد أبدًا.
/// مقتبس من التصميم المعتمد في playhub-fresh-ui (لون أخضر فقط).
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'theme.dart';

class NeonGamepadPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 120, size.height / 80);
    canvas.save();
    canvas.translate(
      (size.width - 120 * scale) / 2,
      (size.height - 80 * scale) / 2,
    );
    canvas.scale(scale);

    const green = AppColors.accent;

    // --- جسم الدراع -------------------------------------------------
    final body = Path()
      ..moveTo(28, 20)
      ..cubicTo(18, 20, 11, 29, 12, 41)
      ..cubicTo(13, 53, 18, 61, 27, 59)
      ..cubicTo(33, 57, 37, 51, 41, 47)
      ..lineTo(79, 47)
      ..cubicTo(83, 51, 87, 57, 93, 59)
      ..cubicTo(102, 61, 107, 53, 108, 41)
      ..cubicTo(109, 29, 102, 20, 92, 20)
      ..cubicTo(72, 15, 48, 15, 28, 20)
      ..close();

    canvas.drawPath(
      body,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(12, 0),
          const Offset(108, 0),
          [green.withOpacity(0.10), green.withOpacity(0.06)],
        ),
    );
    for (final (width, color) in [
      (9.0, green.withOpacity(0.12)),
      (5.0, green.withOpacity(0.28)),
    ]) {
      canvas.drawPath(
        body,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    canvas.drawPath(
      body,
      Paint()
        ..color = green
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    // خط أبيض ساخن فوق الحدّ الأخضر.
    canvas.drawPath(
      body,
      Paint()
        ..color = Colors.white.withOpacity(0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    void neonShape(Path p, Color core) {
      canvas.drawPath(
        p,
        Paint()
          ..color = core.withOpacity(0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawPath(p, Paint()..color = core);
    }

    void neonCircle(Offset c, double r, Color core) {
      canvas.drawCircle(
        c,
        r + 2.5,
        Paint()..color = core.withOpacity(0.30),
      );
      canvas.drawCircle(c, r, Paint()..color = core);
    }

    // D-pad (يسار).
    final dpad = Path()
      ..addRRect(RRect.fromLTRBR(27, 31, 45, 37, const Radius.circular(2.5)))
      ..addRRect(RRect.fromLTRBR(33, 25, 39, 43, const Radius.circular(2.5)));
    neonShape(dpad, green);

    // أزرار الأكشن (يمين).
    for (final c in [
      const Offset(84, 27),
      const Offset(91, 34),
      const Offset(84, 41),
      const Offset(77, 34),
    ]) {
      neonCircle(c, 3.4, green);
    }

    // عصا التحكم.
    neonCircle(const Offset(52, 41), 3.8, green);
    neonCircle(const Offset(68, 41), 3.8, green);

    // زرّا Start / Select.
    neonShape(
      Path()
        ..addRRect(RRect.fromLTRBR(55, 24, 60, 26.5, const Radius.circular(1.2)))
        ..addRRect(RRect.fromLTRBR(62, 24, 67, 26.5, const Radius.circular(1.2))),
      Colors.white,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// شعار الدراع الأخضر وحده — بلا حاوية أو إطار أو نص.
class NeonGamepadIcon extends StatelessWidget {
  /// عرض الدراع؛ الارتفاع يتبع نسبة 120:80.
  final double size;

  const NeonGamepadIcon({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.68,
      child: CustomPaint(painter: NeonGamepadPainter()),
    );
  }
}

/// خطوط حركة حول الدراع الدوّار: ثلاثة أقواس متلاشية تطارد بعضها.
class _MotionLinesPainter extends CustomPainter {
  final double progress; // 0..1

  const _MotionLinesPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.40;
    final base = progress * 2 * math.pi;
    for (var i = 0; i < 3; i++) {
      final start = base + i * (2 * math.pi / 3);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        0.55,
        false,
        Paint()
          ..color = AppColors.accent.withOpacity([0.9, 0.55, 0.3][i])
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
    for (final angle in [base + math.pi / 2, base + math.pi]) {
      canvas.drawCircle(
        center +
            Offset(math.cos(angle) * (radius + 6),
                math.sin(angle) * (radius + 6)),
        2.5,
        Paint()..color = Colors.white.withOpacity(0.7),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MotionLinesPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// مؤشر التحميل: الدراع الأخضر يدور دورانًا مسطّحًا ثنائي الأبعاد
/// (rotateZ حول مركزه) مع خطوط حركة — بلا أي انقلاب 3D.
class SpinningGamepadLoader extends StatefulWidget {
  /// عرض الدراع نفسه.
  final double size;

  const SpinningGamepadLoader({super.key, this.size = 96});

  @override
  State<SpinningGamepadLoader> createState() => _SpinningGamepadLoaderState();
}

class _SpinningGamepadLoaderState extends State<SpinningGamepadLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _c.value;
        return Transform.translate(
          offset: Offset(0, -5 * math.sin(t * 2 * math.pi)),
          child: SizedBox(
            width: widget.size * 1.5,
            height: widget.size * 1.5,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: Size.square(widget.size * 1.5),
                  painter: _MotionLinesPainter(t),
                ),
                // دوران مسطّح 2D حول المركز (rotateZ) — مثل المروحة.
                RotationTransition(
                  turns: _c,
                  child: NeonGamepadIcon(size: widget.size),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// شاشة البداية: خلفية سوداء، دراع أخضر كبير يدور بشكل مسطّح،
/// عنوان «PlayHub Manager»، ولمعة بيضاء مائلة تعبر الشاشة (shine).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shine = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat();

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        children: [
          const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SpinningGamepadLoader(size: 120),
                SizedBox(height: 24),
                Text(
                  'PlayHub Manager',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                    fontFamily: 'Cairo',
                  ),
                ),
              ],
            ),
          ),
          // لمعة مائلة تعبر الشاشة من اليسار لليمين.
          AnimatedBuilder(
            animation: _shine,
            builder: (context, child) {
              final width = MediaQuery.of(context).size.width;
              final x = -140 + _shine.value * (width + 280);
              return Positioned(
                left: x,
                top: 0,
                bottom: 0,
                child: Transform.rotate(
                  angle: 0.35,
                  child: Container(
                    width: 80,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withOpacity(0.0),
                          Colors.white.withOpacity(0.14),
                          Colors.white.withOpacity(0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
