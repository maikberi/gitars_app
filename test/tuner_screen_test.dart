import 'package:gitars_app/features/tuner/tuner_artwork.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitars_app/features/tuner/tuner_screen.dart';

void main() {
  testWidgets('Full height scrolling grid and fixed marker level',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final size in [
      const Size(390, 724),
      const Size(320, 540),
      const Size(476, 888)
    ]) {
      tester.view.physicalSize = size;
      await tester
          .pumpWidget(const MaterialApp(home: Scaffold(body: TunerScreen())));
      await tester.pump();
      final grid = find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is TunerGridPainter);
      final area = tester.getSize(grid);
      expect(area.height, greaterThan(size.height * .5));
      expect(tester.getBottomLeft(find.text('Стандартный строй')).dy,
          lessThan(tester.getTopLeft(find.text('0')).dy));
      expect(tester.getTopLeft(find.text('Включить микрофон')).dy,
          greaterThan(area.height * .7));
      final painter =
          tester.widget<CustomPaint>(grid).painter as TunerGridPainter;
      final phase = painter.scroll.value;
      final left = TunerGridPainter([-25], painter.scroll).marker(area);
      await tester.pump(const Duration(milliseconds: 120));
      expect(painter.scroll.value, isNot(phase));
      final right = TunerGridPainter([25], painter.scroll).marker(area);
      expect(left.dy, right.dy);
      expect(left.dx, lessThan(right.dx));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('A peg selects its octave and turns off auto detection',
      (tester) async {
    tester.view.physicalSize = const Size(320, 650);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: TunerScreen())));
    final auto = find.byType(Switch);
    expect(tester.widget<Switch>(auto).value, isTrue);
    await tester.ensureVisible(find.text('E4'));
    await tester.tap(find.text('E4'));
    await tester.pump();
    expect(tester.widget<Switch>(auto).value, isFalse);
    expect(find.text('E4'), findsNWidgets(2));
    expect(find.text('E2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
