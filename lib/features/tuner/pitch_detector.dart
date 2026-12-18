import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:record/record.dart';

/// Результат распознавания высоты звука: сама частота и ближайшая нота.
class PitchResult {
  const PitchResult({
    required this.frequency,
    required this.noteName,
    required this.centsOff,
  });

  final double frequency;
  final String noteName;

  /// Отклонение в центах от идеальной частоты ноты: 0 — попадание в ноту,
  /// отрицательное — ниже, положительное — выше.
  final double centsOff;
}

/// Слушает микрофон и определяет частоту основного тона в реальном времени
/// с помощью автокорреляции сигнала (без внешних C/DSP-библиотек).
class PitchDetector {
  static const int sampleRate = 44100;
  static const List<String> _noteNames = [
    'C',
    'C#',
    'D',
    'D#',
    'E',
    'F',
    'F#',
    'G',
    'G#',
    'A',
    'A#',
    'B',
  ];

  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _subscription;
  final _controller = StreamController<PitchResult?>.broadcast();
  final _pendingSamples = <double>[];
  Future<void>? _starting;
  bool _disposed = false;

  static const _frameLength = 3072;

  Stream<PitchResult?> get pitchStream => _controller.stream;

  Future<bool> hasPermission() => _recorder.hasPermission();

  Future<void> start() {
    final pending = _start();
    _starting = pending;
    return pending;
  }

  Future<void> _start() async {
    if (!await hasPermission()) {
      throw StateError('Нет разрешения на использование микрофона');
    }
    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: sampleRate,
        numChannels: 1,
      ),
    );
    if (!_disposed) _subscription = stream.listen(_onAudioChunk);
  }

  void _onAudioChunk(Uint8List bytes) {
    if (_disposed) return;
    _pendingSamples.addAll(_pcm16ToDoubles(bytes));
    while (_pendingSamples.length >= _frameLength) {
      final samples = _pendingSamples.sublist(0, _frameLength);
      _pendingSamples.removeRange(0, _frameLength);
      final frequency = detectFrequency(samples, sampleRate);
      _controller.add(frequency == null ? null : _toNote(frequency));
    }
  }

  List<double> _pcm16ToDoubles(Uint8List bytes) {
    final byteData = ByteData.sublistView(bytes);
    final length = bytes.length ~/ 2;
    final samples = List<double>.filled(length, 0);
    for (int i = 0; i < length; i++) {
      final value = byteData.getInt16(i * 2, Endian.little);
      samples[i] = value / 32768.0;
    }
    return samples;
  }

  static double? detectFrequency(List<double> buffer, int sampleRate) {
    final size = buffer.length;
    if (size < 512) return null;

    double rms = 0;
    for (final s in buffer) {
      rms += s * s;
    }
    rms = sqrt(rms / size);
    if (rms < 0.01) return null;

    final minLag = (sampleRate / 800).floor();
    final maxLag = min(size ~/ 2, (sampleRate / 60).ceil());
    final correlations = List<double>.filled(maxLag + 1, 0);
    double strongest = 0;
    for (var lag = minLag - 1; lag <= maxLag; lag++) {
      double products = 0;
      double firstEnergy = 0;
      double secondEnergy = 0;
      for (var i = 0; i < size - maxLag; i += 3) {
        final a = buffer[i];
        final b = buffer[i + lag];
        products += a * b;
        firstEnergy += a * a;
        secondEnergy += b * b;
      }
      final energy = sqrt(firstEnergy * secondEnergy);
      if (energy == 0) continue;
      final correlation = products / energy;
      correlations[lag] = correlation;
      strongest = max(strongest, correlation);
    }

    // The earliest strong peak is the fundamental period. Later peaks
    // may be nearly as strong and would report a lower octave.
    final threshold = max(.65, strongest * .92);
    for (var lag = minLag; lag < maxLag; lag++) {
      final left = correlations[lag - 1];
      final peak = correlations[lag];
      final right = correlations[lag + 1];
      if (peak < threshold || peak <= left || peak < right) continue;
      final curvature = left - 2 * peak + right;
      final shift = curvature == 0 ? 0.0 : (left - right) / (2 * curvature);
      return sampleRate / (lag + shift);
    }
    return null;
  }

  PitchResult _toNote(double frequency) {
    final midi = 69 + 12 * (log(frequency / 440) / ln2);
    final roundedMidi = midi.round();
    final centsOff = (midi - roundedMidi) * 100;
    final noteName = _noteNames[((roundedMidi % 12) + 12) % 12];
    return PitchResult(
        frequency: frequency, noteName: noteName, centsOff: centsOff);
  }

  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
    _pendingSamples.clear();
    await _recorder.stop();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_disposeRecorder());
  }

  Future<void> _disposeRecorder() async {
    try {
      await _starting;
    } catch (_) {
      // A denied microphone request still leaves the recorder to dispose.
    }
    await _subscription?.cancel();
    await _recorder.dispose();
    await _controller.close();
  }
}
