import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

Color pitchColor(double cents) {
  const colors = [
    AppColors.primary,
    Color(0xffffe431),
    Color(0xffff8a18),
    Color(0xffff3838),
  ];
  final t = ((cents.abs() - 3) / 14).clamp(0.0, 3.0);
  final i = math.min(2, t.floor());
  return Color.lerp(colors[i], colors[i + 1], t - i)!;
}

class TunerGridPainter extends CustomPainter {
  TunerGridPainter(this.trace, this.scroll) : super(repaint: scroll);
  final Animation<double> scroll;

  Offset marker(Size size) => Offset(
        size.width * (.5 + .0087 * trace.last.clamp(-50, 50)),
        size.height * .435,
      );
  final List<double> trace;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, center = w / 2;
    final grid = Paint()..strokeWidth = .55;
    final step = w / 15.5;
    for (var i = -7; i <= 7; i++) {
      final x = center + i * step;
      grid.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          Colors.white.withValues(alpha: .26 * (1 - i.abs() / 8)),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size);
      canvas.drawLine(Offset(x, 0), Offset(x, h), grid);
    }
    for (double y = scroll.value * step; y < h; y += step) {
      grid.shader = LinearGradient(
        colors: [
          Colors.transparent,
          Colors.white.withValues(
            alpha: .23 * (1 - ((y / h - .5) * 2).abs()).clamp(0.0, 1.0),
          ),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size);
      canvas.drawLine(Offset(0, y), Offset(w, y), grid);
    }
    final axis = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, Color(0xaa64e3ff), Colors.transparent],
        stops: [.27, .55, .9],
      ).createShader(Offset.zero & size);
    canvas.drawLine(Offset(center, 0), Offset(center, h), axis);
    if (trace.isEmpty) return;
    Offset point(int i) => Offset(
          center + w * .0087 * trace[trace.length - 1 - i].clamp(-50, 50),
          h * (.435 + i * .015),
        );
    final tip = marker(size);
    final color = pitchColor(trace.last);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i < trace.length; i++) {
      final a = point(i - 1), b = point(i), mid = (a.dy + b.dy) / 2;
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(a.dx, mid, b.dx, mid, b.dx, b.dy);
      final opacity = math.min(1.0, (32 - i) / 13);
      final shade = pitchColor(trace[trace.length - i]);
      canvas.drawPath(
        path,
        stroke
          ..color = shade.withValues(alpha: opacity * .55)
          ..strokeWidth = 4
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawPath(
        path,
        stroke
          ..color = shade.withValues(alpha: opacity)
          ..strokeWidth = 1.6
          ..maskFilter = null,
      );
    }
    final ink = Paint()..color = color;
    canvas.drawCircle(tip, 4.2, ink);
    final n = trace.last.round();
    final label = TextPainter(
      text: TextSpan(
        text: '${n > 0 ? '+' : ''}$n',
        style: const TextStyle(
          fontSize: 13,
          color: Colors.black,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = math.max(30.0, label.width + 14);
    final x = (tip.dx - 6).clamp(width / 2 + 2, w - width / 2 - 2);
    final rect = Rect.fromCenter(
      center: Offset(x, tip.dy - 20),
      width: width,
      height: 19,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(12)),
      ink,
    );
    canvas.drawPath(
      Path()
        ..moveTo(x - 3, rect.bottom - 1)
        ..lineTo(x + 4, rect.bottom - 1)
        ..lineTo(tip.dx, tip.dy - 4)
        ..close(),
      ink,
    );
    label.paint(
      canvas,
      rect.center - Offset(label.width / 2, label.height / 2),
    );
  }

  @override
  bool shouldRepaint(TunerGridPainter oldDelegate) =>
      oldDelegate.trace != trace;
}
