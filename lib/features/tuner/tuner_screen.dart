import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/services/profile_store.dart';
import 'package:flutter/scheduler.dart' show TickerCanceled;
import 'package:flutter/services.dart';

import 'pitch_detector.dart';
import 'tuner_artwork.dart';

class TunerScreen extends StatefulWidget {
  const TunerScreen({super.key});

  @override
  State<TunerScreen> createState() => _TunerScreenState();
}

class _TunerScreenState extends State<TunerScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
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

  late final _clock = AnimationController.unbounded(vsync: this);
  final _detector = PitchDetector();
  final _time = Stopwatch()..start();
  final _completed = <int>{};
  final _recentCents = <double>[];
  StreamSubscription<PitchResult?>? _subscription;
  Duration? _stableSince;
  Duration? _pulseAt;
  Timer? _signalTimeout;
  int? _lastConfirmed;
  String _tuning = 'Стандартный строй';
  int? _activeString;
  int? _candidate;
  int _candidateFrames = 0;
  double? _cents;
  double? _frequency;
  double _level = 0;
  bool _auto = true;
  bool _tuned = false;
  bool _listening = false;
  bool _busy = false;
  bool _haptics = true;
  bool _foreground = true;
  bool _reduceMotion = false;
  String? _error;

  List<int> get _strings => _tunings[_tuning]!;
  String _note(int midi) => '${_notes[midi % 12]}${midi ~/ 12 - 1}';

  Widget _noteLabel(String note, double size) => Text.rich(
        TextSpan(
          text: note.substring(0, 1),
          children: note.length == 1
              ? null
              : [
                  TextSpan(
                    text: note.substring(1),
                    style: TextStyle(fontSize: size * .56, letterSpacing: 0),
                  ),
                ],
        ),
        style: TextStyle(
          fontSize: size,
          height: .98,
          letterSpacing: size > 40 ? -1.8 : -.25,
          fontWeight: FontWeight.w800,
        ),
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_syncMicrophone());
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _updateAnimation();
  }

  void _updateAnimation() {
    if (!_foreground || _reduceMotion) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      unawaited(_clock
          .animateTo(_clock.value + 86400, duration: const Duration(days: 1))
          .orCancel
          .catchError((Object error) {
        if (error is! TickerCanceled) throw error;
      }));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Inactive is also used while the OS microphone permission sheet is open.
    if (state == AppLifecycleState.inactive) return;
    _foreground = state == AppLifecycleState.resumed;
    _updateAnimation();
    unawaited(_syncMicrophone());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_subscription?.cancel());
    _signalTimeout?.cancel();
    _detector.dispose();
    _clock.dispose();
    super.dispose();
  }

  void _clearReading() {
    _recentCents.clear();
    _cents = null;
    _frequency = null;
    _stableSince = null;
    _signalTimeout?.cancel();
    _tuned = false;
    _level = 0;
    _candidate = null;
    _candidateFrames = 0;
  }

  void _read(PitchResult? reading) {
    if (!mounted || !_listening) return;
    final now = _time.elapsed;
    setState(() {
      if (reading == null ||
          !reading.frequency.isFinite ||
          reading.frequency <= 0) {
        _level *= .72;
        _stableSince = null;
        _candidate = null;
        _candidateFrames = 0;
        return;
      }
      final midi = 69 + 12 * math.log(reading.frequency / 440) / math.ln2;
      if (_auto) {
        var nearest = 0;
        for (var i = 1; i < _strings.length; i++) {
          if ((midi - _strings[i]).abs() < (midi - _strings[nearest]).abs())
            nearest = i;
        }
        if ((midi - _strings[nearest]).abs() > 1.75) {
          _clearReading();
          return;
        }
        if (nearest != _activeString) {
          if (_candidate != nearest) {
            _candidate = nearest;
            _candidateFrames = 0;
          }
          if (++_candidateFrames < 2) return;
          _clearReading();
          _activeString = nearest;
        } else {
          _candidate = null;
          _candidateFrames = 0;
        }
      }
      final target = _activeString;
      if (target == null) return;
      final rawCents = (midi - _strings[target]) * 100;
      if (rawCents.abs() > (_auto ? 175 : 350)) {
        _clearReading();
        return;
      }
      _recentCents.add(rawCents);
      if (_recentCents.length > 5) _recentCents.removeAt(0);
      final ordered = [..._recentCents]..sort();
      final cents = ordered[ordered.length ~/ 2];
      _signalTimeout?.cancel();
      _signalTimeout = Timer(const Duration(milliseconds: 240), () {
        if (mounted) setState(_clearReading);
      });
      _level += (reading.amplitude - _level) * .35;
      _cents = _cents == null ? cents : _cents! + (cents - _cents!) * .34;
      _frequency =
          440.0 * math.pow(2, (_strings[target] - 69 + _cents! / 100) / 12);
      final tolerance = _tuned ? 5 : 3;
      if (_cents!.abs() > tolerance || rawCents.abs() > tolerance) {
        _stableSince = null;
        _tuned = false;
        if (cents.abs() > 7) {
          _completed.remove(target);
          if (_lastConfirmed == target) _lastConfirmed = null;
        }
      } else if (!_tuned) {
        _stableSince ??= now;
        if (now - _stableSince! >= const Duration(milliseconds: 280)) {
          _tuned = true;
          _lastConfirmed = target;
          if (_completed.add(target)) {
            if (!_reduceMotion) {
              _pulseAt = Duration(milliseconds: (_clock.value * 1000).round());
            }
            if (context.read<ProfileStore?>()?.tunerHaptics ?? _haptics) {
              unawaited(HapticFeedback.selectionClick());
            }
          }
        }
      }
    });
  }

  Future<void> _syncMicrophone() async {
    if (!mounted || _busy || _foreground == _listening) return;
    final start = _foreground;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (start) {
        await _detector.start();
        if (mounted) _subscription ??= _detector.pitchStream.listen(_read);
      } else {
        await _detector.stop();
      }
      if (!mounted) return;
      setState(() {
        _listening = start;
        _clearReading();
      });
    } catch (_) {
      if (mounted)
        setState(() =>
            _error = 'Разрешите доступ в настройках браузера или телефона');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        if (_error == null && _foreground != _listening) {
          unawaited(_syncMicrophone());
        }
      }
    }
  }

  void _selectTuning(String tuning) {
    setState(() {
      _tuning = tuning;
      _activeString = _auto ? null : _activeString ?? 0;
      _completed.clear();
      _lastConfirmed = null;
      _pulseAt = null;
      _clearReading();
    });
  }

  void _settings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: tunerPanel,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const ListTile(
                  title: Text('Настройки тюнера'),
                  subtitle: Text('Опорная частота A4 · 440 Гц')),
              SwitchListTile(
                title: const Text('Вибрация при точной настройке'),
                value: context.watch<ProfileStore?>()?.tunerHaptics ?? _haptics,
                onChanged: (value) {
                  final profile = context.read<ProfileStore?>();
                  if (profile != null) {
                    unawaited(profile.setTunerHaptics(value));
                  } else {
                    setSheetState(() => _haptics = value);
                  }
                },
              ),
            ]),
          ),
        ),
      ),
    );
  }

  bool get _confirmed =>
      _tuned ||
      (_cents == null &&
          _lastConfirmed != null &&
          _lastConfirmed == _activeString);

  String get _status {
    if (!_listening) return 'Нет сигнала';
    if (_cents == null) {
      return _confirmed ? 'Струна настроена' : 'Сыграйте струну';
    }
    if (_tuned) return 'В строю';
    if (_cents!.abs() <= 3) return 'Проверяем строй';
    return _cents! < 0 ? 'Подтяните' : 'Ослабьте';
  }

  ({String title, String body}) get _hint {
    if (_busy) return (title: 'Микрофон', body: 'Подключение…');
    if (_error != null) return (title: 'Микрофон недоступен', body: _error!);
    if (!_listening)
      return (title: 'Подключаем микрофон', body: 'Подождите немного');
    if (_confirmed) {
      if (_completed.length == 6)
        return (title: 'Гитара настроена', body: 'Все шесть струн в строю');
      for (var step = 1; step < 6; step++) {
        final index = (_activeString! + step) % 6;
        if (!_completed.contains(index)) {
          return (
            title: '${_note(_strings[_activeString!])} настроена',
            body: 'Сыграйте ${_note(_strings[index])} на ${6 - index}-й струне'
          );
        }
      }
    }
    if (_cents == null) {
      return (title: 'Сыграйте струну', body: 'Тюнер слушает');
    }
    if (_cents!.abs() <= 3)
      return (
        title: 'Дайте струне прозвучать',
        body: 'Проверяем стабильность ноты'
      );
    return _cents! < 0
        ? (title: 'Подтяните струну', body: 'Плавно увеличивайте натяжение')
        : (title: 'Ослабьте струну', body: 'Немного уменьшите натяжение');
  }

  Widget _header() => Column(children: [
        Row(children: [
          const Expanded(
              child: Text('Тюнер',
                  style: TextStyle(
                      fontSize: 30,
                      letterSpacing: -.75,
                      fontWeight: FontWeight.w800))),
          IconButton(
            tooltip: 'Настройки тюнера',
            onPressed: _settings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: DecoratedBox(
              decoration: _panel(),
              child: PopupMenuButton<String>(
                tooltip: 'Выбрать строй',
                initialValue: _tuning,
                onSelected: _selectTuning,
                itemBuilder: (_) => [
                  for (final tuning in _tunings.keys)
                    PopupMenuItem(value: tuning, child: Text(tuning)),
                ],
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  child: Row(children: [
                    const CustomPaint(
                        size: Size.square(22), painter: GuitarIconPainter()),
                    const SizedBox(width: 7),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          const Text('Гитара',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          Text(_tuning,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: tunerSecondary, fontSize: 13)),
                        ])),
                    const Icon(Icons.expand_more_rounded, size: 17),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          DecoratedBox(
            decoration: _panel(),
            child: Padding(
              padding: const EdgeInsets.only(left: 10, right: 3),
              child: Row(children: [
                const Text('Авто',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                Semantics(
                  label: 'Автоматическое определение струны',
                  child: Switch(
                    value: _auto,
                    activeThumbColor: Colors.white,
                    activeTrackColor: tunerNeon,
                    onChanged: (value) => setState(() {
                      _auto = value;
                      _activeString = value ? null : _activeString ?? 0;
                      _clearReading();
                    }),
                  ),
                ),
              ]),
            ),
          ),
        ]),
      ]);

  Widget _reading() {
    final note = _activeString == null ? '–' : _note(_strings[_activeString!]);
    final hz = _frequency;
    final cents = _cents?.round();
    final color = _confirmed
        ? tunerSuccess
        : cents == null
            ? tunerSecondary
            : cents < 0
                ? tunerViolet
                : tunerWarm;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      _noteLabel(note, 78),
      const SizedBox(height: 4),
      DecoratedBox(
        decoration: BoxDecoration(
            color: color.withValues(alpha: .13),
            border: Border.all(color: color.withValues(alpha: .35)),
            borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (_confirmed) ...[
              Icon(Icons.check_circle_rounded, color: color, size: 15),
              const SizedBox(width: 4),
            ],
            Text(_status,
                style: TextStyle(
                    color: color, fontSize: 14, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
      if (hz != null && cents != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
              '${hz.toStringAsFixed(2).replaceFirst('.', ',')} Гц · ${cents > 0 ? '+' : ''}$cents ¢',
              style: const TextStyle(color: tunerSecondary, fontSize: 13)),
        ),
    ]);
  }

  Widget _stringPicker(double size) => Column(children: [
        const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Струны',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 21)),
          Text('440 Гц', style: TextStyle(color: tunerSecondary, fontSize: 13)),
        ]),
        const SizedBox(height: 7),
        Row(children: [
          for (var index = 0; index < 6; index++) ...[
            if (index > 0) const SizedBox(width: 6),
            Expanded(
                child: SizedBox(
              height: size,
              child: Semantics(
                selected: index == _activeString,
                button: true,
                child: DecoratedBox(
                  decoration: _panel(selected: index == _activeString),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() {
                      _activeString = index;
                      _auto = false;
                      _lastConfirmed = null;
                      _clearReading();
                    }),
                    child: Stack(children: [
                      Center(child: _noteLabel(_note(_strings[index]), 23)),
                      if (_completed.contains(index))
                        const Positioned(
                          right: 3,
                          top: 3,
                          child: Icon(Icons.check_circle,
                              size: 12, color: tunerSuccess),
                        ),
                    ]),
                  ),
                ),
              ),
            )),
          ],
        ]),
      ]);

  Widget _hintCard() {
    final hint = _hint;
    return DecoratedBox(
      decoration: _panel(selected: _confirmed),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tunerNeon.withValues(alpha: .12),
              border: Border.all(color: tunerNeon.withValues(alpha: .7)),
              boxShadow: [
                BoxShadow(
                    color: tunerNeon.withValues(alpha: .26), blurRadius: 13)
              ],
            ),
            child: Icon(
              _confirmed
                  ? Icons.check_rounded
                  : _listening
                      ? Icons.mic_rounded
                      : Icons.mic_none_rounded,
              color: _confirmed ? tunerSuccess : tunerNeon,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(hint.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 17)),
                const SizedBox(height: 2),
                Text(hint.body,
                    style:
                        const TextStyle(color: tunerSecondary, fontSize: 13)),
              ])),
          if (_error != null)
            IconButton(
              onPressed: _syncMicrophone,
              tooltip: 'Повторить подключение',
              icon: const Icon(Icons.refresh_rounded),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
            gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff232070), Color(0xff0b102f), Color(0xff090d21)],
          stops: [0, .50, 1],
        )),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 490),
              child: LayoutBuilder(builder: (context, bounds) {
                final compact = bounds.maxHeight < 630;
                final graph = (bounds.maxHeight - (compact ? 253 : 270))
                    .clamp(253.0, 415.0);
                final button = ((bounds.maxWidth - 58) / 6).clamp(39.0, 58.0);
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 11),
                  child: Column(children: [
                    _header(),
                    const SizedBox(height: 5),
                    SizedBox(
                      height: graph,
                      width: double.infinity,
                      child: TunerVisual(
                        clock: _clock,
                        level: _level,
                        cents: _cents,
                        tuned: _confirmed,
                        pulseAt: _pulseAt,
                        child: Stack(children: [
                          Positioned.fill(
                            top: graph * .14,
                            bottom: graph * .16,
                            child: Center(child: _reading()),
                          ),
                        ]),
                      ),
                    ),
                    _stringPicker(button),
                    SizedBox(height: compact ? 9 : 13),
                    _hintCard(),
                  ]),
                );
              }),
            ),
          ),
        ),
      );
}

BoxDecoration _panel({bool selected = false}) => BoxDecoration(
      color: selected
          ? const Color(0xff11354b)
          : tunerPanel.withValues(alpha: .86),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
          color: selected ? tunerNeon : tunerBorder, width: selected ? 1.8 : 1),
      boxShadow: selected
          ? [BoxShadow(color: tunerNeon.withValues(alpha: .32), blurRadius: 11)]
          : null,
    );
