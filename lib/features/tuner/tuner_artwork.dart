import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class TunerGridPainter extends CustomPainter {
  const TunerGridPainter({required this.trace});

  final List<double> trace;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final center = size.width / 2;
    const spacing = 34.0;
    canvas.saveLayer(bounds, Paint());
    final lines = Paint()..color = Colors.white.withValues(alpha: .18);
    for (var i = -((center / spacing).ceil());
        i <= (center / spacing).ceil();
        i++) {
      final x = center + spacing * i;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), lines);
    }
    for (double y = 7; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), lines);
    }
    canvas.drawLine(
      Offset(center, 0),
      Offset(center, size.height),
      Paint()..color = AppColors.primary.withValues(alpha: .65),
    );
    final vertical = Paint()
      ..blendMode = BlendMode.dstIn
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          Colors.white,
          Colors.white,
          Colors.transparent
        ],
        stops: [0, .24, .57, 1],
      ).createShader(bounds);
    canvas.drawRect(bounds, vertical);
    final horizontal = Paint()
      ..blendMode = BlendMode.dstIn
      ..shader = const LinearGradient(
        colors: [
          Colors.transparent,
          Colors.white,
          Colors.white,
          Colors.transparent
        ],
        stops: [0, .17, .83, 1],
      ).createShader(bounds);
    canvas.drawRect(bounds, horizontal);
    canvas.restore();

    if (trace.isEmpty) return;
    Offset point(int i) => Offset(
          center + center * .79 * (trace[i].clamp(-50, 50) / 50),
          165 + (trace.length - 1 - i) * math.max(1, (size.height - 231) / 31),
        );
    for (var i = 1; i < trace.length; i++) {
      canvas.drawLine(
          point(i - 1),
          point(i),
          Paint()
            ..color = AppColors.primary.withValues(alpha: i / trace.length)
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round);
    }
    canvas.drawCircle(
        point(trace.length - 1), 4, Paint()..color = AppColors.primary);
  }

  @override
  bool shouldRepaint(TunerGridPainter oldDelegate) =>
      trace != oldDelegate.trace;
}

class HeadstockPainter extends CustomPainter {
  const HeadstockPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, 0);
    canvas.scale(size.width / 400, size.height / 300);
    final wood = Path()
      ..moveTo(-68, 35)
      ..cubicTo(-52, 28, -24, 10, -7, 10)
      ..cubicTo(16, 9, 35, 21, 69, 26)
      ..quadraticBezierTo(62, 145, 66, 205)
      ..quadraticBezierTo(39, 229, 33, 252)
      ..lineTo(33, 300)
      ..lineTo(-33, 300)
      ..lineTo(-33, 252)
      ..quadraticBezierTo(-42, 228, -64, 205)
      ..quadraticBezierTo(-58, 145, -68, 35)
      ..close();
    canvas.drawPath(
        wood,
        Paint()
          ..shader = const LinearGradient(
            colors: [
              Color(0xff462319),
              Color(0xff996044),
              Color(0xff663c2a),
              Color(0xff2e1813)
            ],
            stops: [0, .29, .7, 1],
          ).createShader(const Rect.fromLTWH(-70, 0, 140, 300)));
    canvas.save();
    canvas.clipPath(wood);
    for (var i = -67; i <= 67; i += 3) {
      final grain = Path()
        ..moveTo(i.toDouble(), 10)
        ..cubicTo(i + 8, 105, i - 10, 204, i.toDouble(), 300);
      canvas.drawPath(
          grain,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = Colors.black.withValues(alpha: i.isEven ? .15 : .08));
    }
    canvas.restore();
    canvas.drawPath(
        wood,
        Paint()
          ..color = const Color(0xffb7805b)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4);

    for (var side = -1; side <= 1; side += 2) {
      for (var row = 0; row < 3; row++) {
        final y = 69.0 + 60 * row;
        final knob = Rect.fromCenter(
            center: Offset(side * 82, y), width: 24, height: 25);
        canvas.drawLine(
            Offset(side * 46, y),
            Offset(side * 82, y),
            Paint()
              ..color = const Color(0xff858b8a)
              ..strokeWidth = 6);
        canvas.drawRRect(
            RRect.fromRectAndRadius(knob, const Radius.circular(9)),
            Paint()
              ..shader = const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xff4d5655),
                    Color(0xffd9dedd),
                    Color(0xff555c5b)
                  ]).createShader(knob));
        final post = Offset(side * 43, y);
        canvas.drawCircle(post, 7, Paint()..color = const Color(0xffadb6b4));
        canvas.drawCircle(post, 4, Paint()..color = const Color(0xff5b6461));
        final nutX = side * (6 + 8.0 * row);
        final string = Path()
          ..moveTo(post.dx, y)
          ..lineTo(nutX, 255)
          ..lineTo(nutX, 300);
        canvas.drawPath(
            string,
            Paint()
              ..style = PaintingStyle.stroke
              ..color = const Color(0xffddcfb6)
              ..strokeWidth = side < 0 ? 1.2 + row * .17 : .8);
      }
    }
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(-33, 252, 66, 5), const Radius.circular(2)),
        Paint()..color = const Color(0xffe7d9bd));
    canvas.restore();
  }

  @override
  bool shouldRepaint(HeadstockPainter oldDelegate) => false;
}
