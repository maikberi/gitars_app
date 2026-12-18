import 'package:flutter/material.dart';

import '../../data/models/chord.dart';

import 'package:flutter_svg/flutter_svg.dart';

import '../../data/repositories/songs_repository.dart';
import '../theme/app_colors.dart';
import '../utils/cors_proxy.dart';

class ChordCard extends StatelessWidget {
  const ChordCard({super.key, required this.name, this.onTap});

  final String name;
  final VoidCallback? onTap;

  String get _assetPath => 'lib/acords/$name.png';

  @override
  Widget build(BuildContext context) {
    final shape = ChordShape.lookup(name);
    return InkWell(
      onTap: onTap ??
          (shape == null
              ? null
              : () => showModalBottomSheet<void>(
                    context: context,
                    backgroundColor: AppColors.surface,
                    showDragHandle: true,
                    builder: (_) => SafeArea(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(
                              height: 264,
                              width: double.infinity,
                              child: _diagram(shape),
                            ),
                            const Text('6-я струна слева · 1-я справа'),
                            const Padding(
                              padding: EdgeInsets.all(18),
                              child: Text(
                                'О Открытая     × Не играть\n1 — указательный, 2 — средний\n3 — безымянный, 4 — мизинец\nПолоска — баррэ, цифра слева — лад',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  height: 1.6,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.surfaceElevated, AppColors.surface],
          ),
          border: Border.all(color: AppColors.divider),
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Expanded(
              child: shape != null
                  ? _diagram(shape)
                  : SvgPicture.network(
                      withCorsProxyIfWeb(SongsRepository.chordDiagramUrl(name)),
                      fit: BoxFit.contain,
                      placeholderBuilder: (_) =>
                          _AssetFallback(assetPath: _assetPath),
                      errorBuilder: (_, __, ___) =>
                          _AssetFallback(assetPath: _assetPath),
                    ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                name,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssetFallback extends StatelessWidget {
  const _AssetFallback({required this.assetPath});
  final String assetPath;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetPath,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) =>
          const Icon(Icons.music_note_rounded, color: AppColors.textSecondary),
    );
  }
}

Widget _diagram(ChordShape shape) => Semantics(
      label:
          'Лады с шестой струны: ${shape.frets.map((n) => n < 0 ? "пропуск" : n).join(", ")}',
      child: FittedBox(
        child: CustomPaint(size: const Size(164, 150), painter: _Neck(shape)),
      ),
    );

class _Neck extends CustomPainter {
  _Neck(this.shape);
  final ChordShape shape;
  @override
  void paint(Canvas canvas, Size size) {
    const fingering = AppColors.primary;
    const wire = Color(0xff8f9ec2);
    final paint = Paint()..strokeCap = StrokeCap.round;
    double x(int i) => 22 + i * 24.0;
    void label(String s, Offset point, Color color) {
      final text = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, point - Offset(text.width / 2, text.height / 2));
    }

    for (var i = 0; i <= 4; i++) {
      final nut = i == 0 && shape.firstFret == 1;
      final y = 28 + i * 28.0;
      canvas.drawLine(
        Offset(x(0), y),
        Offset(x(5), y),
        paint
          ..color = nut ? AppColors.textPrimary : wire
          ..strokeWidth = nut ? 5 : 1.4,
      );
    }
    if (shape.firstFret > 1) {
      label('${shape.firstFret}', const Offset(7, 42), fingering);
    }
    for (var i = 0; i < 6; i++) {
      canvas.drawLine(
        Offset(x(i), 28),
        Offset(x(i), 140),
        paint
          ..color = wire
          ..strokeWidth = 2.6 - i * .32,
      );
      if (shape.frets[i] <= 0) {
        label(
          shape.frets[i] == 0 ? 'О' : '×',
          Offset(x(i), 11),
          AppColors.textPrimary,
        );
      }
    }
    for (var finger = 1; finger <= 4; finger++) {
      final i = shape.fingers.indexOf(finger);
      if (i < 0) continue;
      final j = shape.fingers.lastIndexOf(finger);
      final y = 42 + (shape.frets[i] - shape.firstFret) * 28.0;
      canvas.drawLine(
        Offset(x(i), y),
        Offset(x(j), y),
        paint
          ..strokeWidth = 21
          ..color = fingering,
      );
      label('$finger', Offset((x(i) + x(j)) / 2, y), AppColors.background);
    }
  }

  @override
  bool shouldRepaint(_Neck oldDelegate) => oldDelegate.shape != shape;
}
