import 'dart:math' as math;

import 'package:flutter/material.dart';

const tunerSuccess = Color(0xff8affba);
const tunerCyan = Color(0xff60e3ff);
const tunerNeon = Color(0xff00e5ff);
const tunerViolet = Color(0xffac76ff);
const tunerWarm = Color(0xffffa773);
const tunerPanel = Color(0xff141b36);
const tunerBorder = Color(0xff29466f);
const tunerSecondary = Color(0xffa9bce8);

class TunerVisual extends StatelessWidget {
  const TunerVisual({
    super.key,
    required this.clock,
    required this.level,
    required this.cents,
    required this.tuned,
    required this.pulseAt,
    required this.child,
  });

  final Animation<double> clock;
  final double level;
  final double? cents;
  final bool tuned;
  final Duration? pulseAt;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: ValueKey(cents != null),
        tween: Tween(end: (cents ?? 0).clamp(-50.0, 50.0)),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 120),
        builder: (context, pointer, child) => RepaintBoundary(
          child: CustomPaint(
            painter: _TunerPainter(
                clock, level, cents == null ? null : pointer, tuned, pulseAt),
            child: child,
          ),
        ),
        child: child,
      );
}

class _TunerPainter extends CustomPainter {
  _TunerPainter(this.clock, this.level, this.pointer, this.tuned, this.pulseAt)
      : super(repaint: clock);

  final Animation<double> clock;
  final double level;
  final double? pointer;
  final bool tuned;
  final Duration? pulseAt;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final cx = size.width / 2;
    final radius = math.min(cx - 27, size.height * .51);
    final arcCenter = Offset(cx, radius + 28);
    final arcRect = Rect.fromCircle(center: arcCenter, radius: radius);
    final arcShader = const SweepGradient(
      startAngle: math.pi,
      endAngle: 2 * math.pi,
      colors: [tunerViolet, tunerCyan, tunerNeon, tunerCyan, tunerViolet],
    ).createShader(arcRect);
    for (final blur in [5.0, 0.0]) {
      canvas.drawArc(
        arcRect,
        math.pi,
        math.pi,
        false,
        Paint()
          ..shader = arcShader
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = blur > 0 ? 7 : 3.5
          ..maskFilter =
              blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null,
      );
    }
    Offset around(double angle, double r) =>
        arcCenter + Offset(math.cos(angle), math.sin(angle)) * r;
    for (var i = 0; i <= 40; i++) {
      final angle = math.pi + math.pi * i / 40;
      final major = i % 10 == 0;
      final color = Color.lerp(tunerNeon, tunerViolet, (i - 20).abs() / 20)!;
      canvas.drawLine(
        around(angle, radius - 3),
        around(angle, radius - (major ? 19 : 11)),
        Paint()
          ..color = color.withValues(alpha: major ? .95 : .54)
          ..strokeWidth = 1.2,
      );
      if (major) {
        final value = i * 2.5 - 50;
        final label = value > 0 ? '+${value.round()}' : '${value.round()}';
        final text = TextPainter(
          text: TextSpan(
              text: label,
              style: const TextStyle(
                  fontSize: 14,
                  color: Colors.white,
                  fontWeight: FontWeight.w600)),
          textDirection: TextDirection.ltr,
        )..layout();
        final point = around(angle, radius + (i == 20 ? 19 : 17));
        text.paint(canvas, point - Offset(text.width / 2, text.height / 2));
      }
    }
    if (pointer case final offset?) {
      final angle = math.pi + (offset + 50) * math.pi / 100;
      final anchor = around(angle, radius + 7);
      final normal = Offset(-math.sin(angle), math.cos(angle));
      final tip = around(angle, radius - 13);
      final marker = Path()
        ..moveTo(anchor.dx + normal.dx * 7, anchor.dy + normal.dy * 7)
        ..lineTo(anchor.dx - normal.dx * 7, anchor.dy - normal.dy * 7)
        ..lineTo(tip.dx, tip.dy)
        ..close();
      canvas.drawPath(
          marker, Paint()..color = tuned ? tunerSuccess : tunerNeon);
    }

    final center = Offset(cx, size.height * .49);
    final r = math.min(size.width * .320, size.height * .31);
    final bounds = Rect.fromCircle(center: center, radius: r * 1.25);
    final warm = (pointer ?? 0) > 5 ? tunerWarm : const Color(0xffd48aff);
    final pulseAge = pulseAt == null ? 2.0 : t - pulseAt!.inMilliseconds / 1000;
    final pulse = pulseAge >= 0 && pulseAge < 1.1
        ? math.sin(math.pi * pulseAge / 1.1)
        : 0.0;
    Path contour(double phase, double scale) {
      final path = Path();
      for (var i = 0; i <= 120; i++) {
        final a = 2 * math.pi * i / 120;
        final organic = tuned ? .72 : 1.0;
        final wave = organic *
            (.066 * math.sin(3 * a + t * .91 + phase) +
                .046 * math.cos(4 * a - t * .71 - phase) +
                .025 * math.sin(5 * a + t * 1.14) +
                level * .085 * math.sin(6 * a + t * 2.1));
        final rr = r *
            scale *
            (1 + wave + .058 * level + .024 * math.sin(t * 1.5) + .042 * pulse);
        final bias = math.cos(a) * (pointer ?? 0) / 50;
        final p = center +
            Offset(
              math.cos(a) * rr * (1.04 + .085 * bias),
              math.sin(a) * rr * .94,
            );
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      return path..close();
    }

    final primary = contour(0, 1);
    final shader = SweepGradient(
      transform: GradientRotation(t * .36),
      colors: [
        const Color(0xffa3f9ff),
        const Color(0xff3675ff),
        warm,
        const Color(0xffe0feff),
        const Color(0xffa3f9ff)
      ],
      stops: const [0, .24, .48, .74, 1],
    ).createShader(bounds);
    for (final layer in [(width: 12.0, blur: 13.0), (width: 5.5, blur: 5.0)]) {
      canvas.drawPath(
          primary,
          Paint()
            ..shader = shader
            ..style = PaintingStyle.stroke
            ..strokeWidth = layer.width
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, layer.blur));
    }
    canvas.drawPath(
        primary,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(.02, .13),
            colors: [Color(0xff070b25), Color(0xff0a1641), Color(0xff2359ba)],
            stops: [0, .55, 1],
          ).createShader(bounds));
    canvas.save();
    canvas.clipPath(primary);
    for (final i in [1, 2]) {
      canvas.drawPath(
          contour(.66 * i, 1 - .088 * i),
          Paint()
            ..shader = shader
            ..style = PaintingStyle.stroke
            ..strokeWidth = i == 1 ? 16 : 5
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    }
    canvas.restore();
    if (tuned || pulse > 0) {
      canvas.drawPath(
          primary,
          Paint()
            ..color = tunerSuccess.withValues(alpha: (.52 + .42 * pulse))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7 + 13 * pulse
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    }
    canvas.drawPath(
        primary,
        Paint()
          ..shader = tuned ? null : shader
          ..color = tuned ? tunerSuccess : Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.1 + level * .7 + 2 * pulse);

    final waveY = size.height * .90;
    final step = size.width * .64 / 28;
    for (var i = 0; i < 29; i++) {
      final edge = (i - 14).abs() / 14;
      final envelope = math.pow(1 - edge, 1.55).toDouble();
      final motion = .54 + .46 * math.sin(t * 6 + i * .48).abs();
      final h =
          3 + size.height * .126 * envelope * (.41 + .83 * level) * motion;
      final x = cx + (i - 14) * step;
      final paint = Paint()
        ..color =
            Color.lerp(tunerNeon, tunerViolet.withValues(alpha: .26), edge)!
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      if (edge < .4) {
        canvas.drawLine(
            Offset(x, waveY - h / 2),
            Offset(x, waveY + h / 2),
            Paint()
              ..color = tunerNeon.withValues(alpha: .45)
              ..strokeWidth = 4
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
      }
      canvas.drawLine(
          Offset(x, waveY - h / 2), Offset(x, waveY + h / 2), paint);
    }
  }

  @override
  bool shouldRepaint(_TunerPainter oldDelegate) =>
      oldDelegate.clock != clock ||
      oldDelegate.level != level ||
      oldDelegate.pointer != pointer ||
      oldDelegate.tuned != tuned ||
      oldDelegate.pulseAt != pulseAt;
}

class GuitarIconPainter extends CustomPainter {
  const GuitarIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = tunerNeon
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final guitar = Path()
      ..moveTo(12, 12)
      ..cubicTo(8, 8, 10, 15, 5, 15)
      ..cubicTo(-1, 17, 4, 25, 9, 22)
      ..cubicTo(12, 20, 10, 18, 14, 17)
      ..cubicTo(17, 16, 15, 14, 14, 13)
      ..lineTo(21, 6)
      ..lineTo(23, 4)
      ..lineTo(20, 1)
      ..lineTo(18, 3)
      ..lineTo(12, 12);
    canvas.drawPath(guitar, paint);
    canvas.drawCircle(const Offset(8, 18), 1.4, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(GuitarIconPainter oldDelegate) => false;
}
