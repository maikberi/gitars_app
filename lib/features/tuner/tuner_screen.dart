import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'pitch_detector.dart';
import 'tuner_artwork.dart';

class TunerScreen extends StatefulWidget {
  const TunerScreen({super.key});

  @override
  State<TunerScreen> createState() => _TunerScreenState();
}

class _TunerScreenState extends State<TunerScreen> {
  static const _tunings = {
    'Стандартный строй': [40, 45, 50, 55, 59, 64],
    'Drop D': [38, 45, 50, 55, 59, 64],
    'DADGAD': [38, 45, 50, 55, 57, 62],
  };
  static const _notes = [
    'C',
    'C♯',
    'D',
    'D♯',
    'E',
    'F',
    'F♯',
    'G',
    'G♯',
    'A',
    'A♯',
    'B'
  ];

  final _detector = PitchDetector();
  StreamSubscription<PitchResult?>? _subscription;
  final _trace = <double>[];
  String _tuning = 'Стандартный строй';
  int? _activeString;
  double? _cents;
  bool _auto = true;
  bool _listening = false;
  bool _busy = false;
  String? _error;

  List<int> get _strings => _tunings[_tuning]!;
  String _note(int midi) => '${_notes[midi % 12]}${midi ~/ 12 - 1}';

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    _detector.dispose();
    super.dispose();
  }

  void _clearReading() {
    _cents = null;
    _trace.clear();
  }

  void _read(PitchResult? reading) {
    if (!mounted || !_listening) return;
    setState(() {
      if (reading == null ||
          !reading.frequency.isFinite ||
          reading.frequency <= 0) {
        _clearReading();
        return;
      }
      final midi = 69 + 12 * math.log(reading.frequency / 440) / math.ln2;
      if (_auto) {
        var nearest = 0;
        for (var i = 1; i < _strings.length; i++) {
          if ((midi - _strings[i]).abs() < (midi - _strings[nearest]).abs()) {
            nearest = i;
          }
        }
        if (nearest != _activeString) _clearReading();
        _activeString = nearest;
      }
      final target = _activeString;
      if (target == null) return;
      _cents = (midi - _strings[target]) * 100;
      _trace.add(_cents!);
      if (_trace.length > 32) _trace.removeAt(0);
    });
  }

  Future<void> _toggleListening() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_listening) {
        await _detector.stop();
      } else {
        await _detector.start();
        if (mounted) _subscription ??= _detector.pitchStream.listen(_read);
      }
      if (!mounted) return;
      setState(() {
        _listening = !_listening;
        _clearReading();
      });
    } catch (_) {
      if (mounted)
        setState(
            () => _error = 'Не удалось включить микрофон. Проверь разрешения.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _peg(int index) {
    final note = _note(_strings[index]);
    final selected = index == _activeString;
    return Semantics(
      selected: selected,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor:
              selected ? AppColors.primary : AppColors.surfaceElevated,
          foregroundColor: selected ? Colors.black : AppColors.textPrimary,
          padding: EdgeInsets.zero,
          minimumSize: const Size(54, 46),
        ),
        onPressed: () => setState(() {
          _auto = false;
          _activeString = index;
          _clearReading();
        }),
        child: Text(note, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cents = _cents;
    final inTune = cents != null && cents.abs() < 3;
    final active = _activeString;
    final note = active == null ? '–' : _note(_strings[active]);
    final status = _error ??
        (!_listening
            ? 'Включи микрофон, чтобы начать'
            : cents == null
                ? 'Сыграй струну'
                : inTune
                    ? 'В строе'
                    : cents < 0
                        ? 'Подтяни струну'
                        : 'Ослабь струну');
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff123322), AppColors.background],
          stops: [0, .54],
        ),
      ),
      child: SafeArea(
        child: LayoutBuilder(builder: (context, constraints) {
          final graphHeight = (constraints.maxHeight * .48).clamp(290.0, 380.0);
          final headHeight =
              (constraints.maxHeight - graphHeight - 65).clamp(220.0, 320.0);
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              SizedBox(
                height: graphHeight,
                child: Stack(
                  children: [
                    Positioned.fill(
                        child: CustomPaint(
                            painter: TunerGridPainter(trace: List.of(_trace)))),
                    Positioned(
                      top: 10,
                      left: 18,
                      right: 12,
                      child: Row(children: [
                        const Expanded(
                          child: Text('Тюнер',
                              style: TextStyle(
                                  fontSize: 27, fontWeight: FontWeight.w800)),
                        ),
                        const Text('Авто'),
                        Switch(
                          value: _auto,
                          onChanged: (value) => setState(() {
                            _auto = value;
                            _activeString = value ? null : _activeString ?? 0;
                            _clearReading();
                          }),
                        ),
                      ]),
                    ),
                    Positioned(
                      left: 18,
                      top: 58,
                      child: PopupMenuButton<String>(
                        tooltip: 'Выбрать строй',
                        initialValue: _tuning,
                        onSelected: (value) => setState(() {
                          _tuning = value;
                          _clearReading();
                        }),
                        itemBuilder: (_) => [
                          for (final tuning in _tunings.keys)
                            PopupMenuItem(value: tuning, child: Text(tuning)),
                        ],
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(children: [
                            Text(_tuning,
                                style: const TextStyle(
                                    color: AppColors.textSecondary)),
                            const Icon(Icons.expand_more_rounded, size: 18),
                          ]),
                        ),
                      ),
                    ),
                    const Positioned(
                      top: 108,
                      left: 18,
                      right: 18,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [Text('−50'), Text('0'), Text('+50')],
                      ),
                    ),
                    if (cents != null)
                      Positioned.fill(
                        top: 137,
                        child: Align(
                          alignment:
                              Alignment((cents.clamp(-50, 50) / 50) * .79, -1),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: inTune
                                  ? AppColors.primary
                                  : AppColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              child: Text(
                                '${cents.round() > 0 ? '+' : ''}${cents.round()} ¢',
                                style: TextStyle(
                                    color: inTune ? Colors.black : Colors.white,
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      bottom: 6,
                      left: 15,
                      right: 15,
                      child: Column(children: [
                        Text(note,
                            style: const TextStyle(
                                fontSize: 53,
                                height: 1.05,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(status,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: _error != null
                                    ? AppColors.error
                                    : inTune
                                        ? AppColors.primary
                                        : AppColors.textSecondary)),
                      ]),
                    ),
                  ],
                ),
              ),
              Center(
                child: SizedBox(
                  width: 400,
                  height: headHeight,
                  child: LayoutBuilder(builder: (context, box) {
                    final inset = box.maxWidth * .035;
                    return Stack(children: [
                      const Positioned.fill(
                          child: CustomPaint(painter: HeadstockPainter())),
                      for (var row = 0; row < 3; row++) ...[
                        Positioned(
                            left: inset,
                            top: box.maxHeight * (.23 + .2 * row) - 23,
                            child: _peg(2 - row)),
                        Positioned(
                            right: inset,
                            top: box.maxHeight * (.23 + .2 * row) - 23,
                            child: _peg(3 + row)),
                      ],
                    ]);
                  }),
                ),
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _toggleListening,
                    icon: Icon(
                        _listening ? Icons.stop_rounded : Icons.mic_rounded),
                    label: Text(_listening ? 'Остановить' : 'Слушать'),
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}
