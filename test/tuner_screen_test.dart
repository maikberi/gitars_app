import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitars_app/features/tuner/tuner_artwork.dart';
import 'package:gitars_app/features/tuner/tuner_screen.dart';

void main() {
  testWidgets('Manual string choice preserves octaves and the tuning menu',
      (tester) async {
    tester.view.physicalSize = const Size(390, 724);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: TunerScreen())));
    final meter = find.byType(TunerVisual);
    expect(meter, findsOneWidget);
    expect(tester.getSize(meter).height, greaterThan(300));
    expect(find.byTooltip('Выбрать строй'), findsOneWidget);
    final auto = find.byType(Switch);
    expect(tester.widget<Switch>(auto).value, isTrue);
    await tester.tap(find.text('E4', findRichText: true));
    await tester.pump();
    expect(tester.widget<Switch>(auto).value, isFalse);
    expect(find.text('E4', findRichText: true), findsNWidgets(2));
    expect(find.text('E2', findRichText: true), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
