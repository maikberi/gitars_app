import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitars_app/features/tuner/pitch_detector.dart';

void main() {
  test('Detect open strings and reject silence', () {
    const rate = PitchDetector.sampleRate;
    expect(PitchDetector.detectFrequency(List.filled(3072, 0.0), rate), isNull);
    for (final midi in [38, 40, 45, 50, 55, 57, 59, 62, 64]) {
      for (final cents in [-45, 0, 23]) {
        final hz = 440 * pow(2, (midi - 69 + cents / 100) / 12);
        final signal = List.generate(3072, (i) {
          final phase = 2 * pi * i * hz / rate;
          return .5 * sin(phase) + .3 * sin(2 * phase);
        });
        final result = PitchDetector.detectFrequency(signal, rate)!;
        expect(1200 * log(result / hz) / ln2, closeTo(0, 1));
      }
    }
  });
}
