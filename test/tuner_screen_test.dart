import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitars_app/features/tuner/tuner_screen.dart';

void main() {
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
