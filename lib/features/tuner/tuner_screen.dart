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

class _TunerScreenState extends State<TunerScreen>
    with SingleTickerProviderStateMixin {
  late final _scroll = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  )..repeat();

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
    _scroll.dispose();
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
      final raw = (midi - _strings[target]) * 100;
      _cents = _cents == null ? raw : _cents! + .36 * (raw - _cents!);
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
      if (mounted) {
        setState(() => _error = 'Проверь доступ к микрофону');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _peg(int index, double width) {
    final selected = index == _activeString;
    return Semantics(
        selected: selected,
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() {
            _auto = false;
            _activeString = index;
            _clearReading();
          }),
          child: Center(
              child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: width * .174,
            height: width * .094,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(40),
                border: Border.all(
                    color: selected ? AppColors.primary : Colors.white12),
                gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: selected
                        ? const [Color(0xff174d92), Color(0xff113564)]
                        : const [
                            AppColors.surfaceElevated,
                            AppColors.surface
                          ])),
            child: Text(_note(_strings[index]),
                style: TextStyle(
                    color: Colors.white,
                    fontSize: width * .044,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w500)),
          )),
        ));
  }

  Widget _head(double width, double height) {
    return SizedBox(
        width: width,
        height: height,
        child: Stack(children: [
          Positioned.fill(
              child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.transparent],
                stops: [.94, 1]).createShader(bounds),
            child: Image.asset('lib/images/headstock.webp',
                fit: BoxFit.fitHeight, excludeFromSemantics: true),
          )),
          for (var row = 0; row < 3; row++)
            Positioned(
                top: height * (.16 + row * .20),
                left: width * .012,
                right: width * .012,
                height: height * .19,
                child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SizedBox(width: width * .20, child: _peg(2 - row, width)),
                      SizedBox(width: width * .20, child: _peg(3 + row, width)),
                    ])),
        ]));
  }

  Widget _header(double w) {
    return Padding(
        padding: EdgeInsets.fromLTRB(w * .05, 8, w * .035, 0),
        child: Row(children: [
          Expanded(
              child: PopupMenuButton<String>(
            tooltip: 'Выбрать строй',
            initialValue: _tuning,
            onSelected: (value) => setState(() {
              _tuning = value;
              if (_auto) _activeString = null;
              _clearReading();
            }),
            itemBuilder: (_) => [
              for (final tuning in _tunings.keys)
                PopupMenuItem(value: tuning, child: Text(tuning))
            ],
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Тюнер',
                      style: TextStyle(
                          fontSize: w * .067,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          color: Colors.white)),
                  Text(_tuning,
                      style:
                          TextStyle(fontSize: w * .035, color: Colors.white70)),
                ]),
          )),
          Text('Авто',
              style: TextStyle(fontSize: w * .035, color: Colors.white)),
          Transform.scale(
              scale: .8,
              child: Switch(
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.primary,
                value: _auto,
                onChanged: (value) => setState(() {
                  _auto = value;
                  _activeString = value ? null : _activeString ?? 0;
                  _clearReading();
                }),
              )),
        ]));
  }

  Widget _reading(double w) {
    final active = _activeString;
    final cents = _cents;
    final action = _listening ? 'Остановить микрофон' : 'Включить микрофон';
    final hint = _error ?? (!_listening ? action : 'Сыграй струну');
    return Tooltip(
        message: action,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _busy ? null : _toggleListening,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (active != null)
              Text(_note(_strings[active]),
                  style: TextStyle(
                      fontSize: w * (cents == null ? .098 : .13),
                      height: 1,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
            if (cents == null)
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(_listening ? Icons.mic : Icons.mic_none,
                    color: AppColors.primary, size: 19),
                const SizedBox(width: 5),
                Flexible(
                    child: Text(_busy ? 'Подожди…' : hint,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 13, color: Colors.white))),
              ]),
          ]),
        ));
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
        color: AppColors.background,
        child: SafeArea(child: LayoutBuilder(builder: (context, box) {
          final w = math.min(box.maxWidth, 560.0);
          final height = math.max(box.maxHeight, w * 1.50);
          final head = math.min(w * .81, height * .48);
          final graph = height - head;
          return SingleChildScrollView(
              child: Column(children: [
            Container(
              height: graph,
              width: double.infinity,
              decoration: const BoxDecoration(
                  gradient: RadialGradient(
                      center: Alignment(0, -.72),
                      radius: 1.05,
                      colors: [
                    AppColors.headerGlow,
                    Color(0xff131e51),
                    AppColors.background
                  ])),
              child: Center(
                  child: SizedBox(
                      width: w,
                      height: graph,
                      child: Stack(children: [
                        Positioned.fill(
                            child: RepaintBoundary(
                                child: CustomPaint(
                                    painter: TunerGridPainter(
                                        List.of(_trace), _scroll)))),
                        _header(w),
                        for (final mark in [-50, 0, 50])
                          Positioned(
                              left: w * (.45 + mark * .0087),
                              width: w * .10,
                              top: graph * .285 - 9,
                              child: Text('${mark > 0 ? '+' : ''}$mark',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontSize: w * .032,
                                      color: Colors.white70))),
                        Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            height: w * .18,
                            child: _reading(w)),
                      ]))),
            ),
            _head(w, head),
          ]));
        })));
  }
}
