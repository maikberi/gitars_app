import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/chord_card.dart';
import '../../data/models/chord_notation.dart';
import '../../data/models/song.dart';
import '../../data/repositories/songs_repository.dart';
import '../../data/services/favorites_store.dart';
import '../../data/services/chords_api_service.dart';
import '../../data/services/licensed_song_api_client.dart';
import '../../data/services/profile_store.dart';
import 'chord_transposer.dart';

class SongDetailScreen extends StatefulWidget {
  const SongDetailScreen({
    super.key,
    required this.song,
    required this.repository,
  });

  final SongSummary song;
  final SongsRepository repository;

  @override
  State<SongDetailScreen> createState() => _SongDetailScreenState();
}

class _SongDetailScreenState extends State<SongDetailScreen>
    with SingleTickerProviderStateMixin {
  late Stream<SongDetails> _stream;
  SongDetails? _latestDetails;
  final _scrollController = ScrollController();
  int _semitones = 0;
  bool _autoScroll = false;
  late final Ticker _scrollTicker = createTicker(_advanceScroll);
  final _scrollClock = Stopwatch()..start();
  final _touchPointers = <int>{};
  Duration _resumeAfter = Duration.zero;
  Duration? _lastFrame;

  @override
  void initState() {
    super.initState();
    _stream = _watchSong();
    final profile = context.read<ProfileStore?>();
    if (profile != null) {
      unawaited(profile.recordSong(widget.song));
      unawaited(_loadScrollSpeed(profile));
    }
  }

  Future<void> _loadScrollSpeed(ProfileStore profile) async {
    await profile.load();
    if (mounted && !_autoScroll) {
      setState(() => _speedIndex = profile.scrollSpeed);
    }
  }

  static const _scrollSpeeds = ProfileStore.scrollSpeeds;
  int _speedIndex = 1;

  Stream<SongDetails> _watchSong() {
    final favorites = context.read<FavoritesStore>();
    return widget.repository.watchSong(widget.song).map((details) {
      _latestDetails = details;
      if (favorites.isFavorite(details.summary)) {
        unawaited(favorites.saveOffline(details));
      }
      return details;
    });
  }

  void _changeSpeed(int step) {
    setState(() =>
        _speedIndex = (_speedIndex + step).clamp(0, _scrollSpeeds.length - 1));
  }

  void _reload() {
    setState(() {
      _stream = _watchSong();
    });
  }

  void _toggleAutoScroll(bool value) {
    if (_autoScroll == value) return;
    setState(() => _autoScroll = value);
    _lastFrame = null;
    if (value) {
      _scrollTicker.start();
    } else {
      _scrollTicker.stop();
    }
  }

  void _deferAutoScroll() {
    _resumeAfter = _scrollClock.elapsed + const Duration(milliseconds: 150);
  }

  void _releasePointer(int pointer) {
    _touchPointers.remove(pointer);
    _deferAutoScroll();
  }

  void _advanceScroll(Duration elapsed) {
    final previous = _lastFrame;
    _lastFrame = elapsed;
    if (previous == null ||
        !_scrollController.hasClients ||
        _touchPointers.isNotEmpty ||
        _scrollClock.elapsed < _resumeAfter ||
        ModalRoute.isCurrentOf(context) == false) {
      return;
    }

    final position = _scrollController.position;
    if (!position.hasContentDimensions ||
        position.isScrollingNotifier.value ||
        position.outOfRange) {
      return;
    }

    // A delayed frame should never catch up by jumping down the page.
    final delta = (elapsed - previous).inMicroseconds.clamp(0, 50000);
    final next =
        (position.pixels + _scrollSpeeds[_speedIndex] * delta / 1000000)
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble();
    if (next != position.pixels) _scrollController.jumpTo(next);
    if (next >= position.maxScrollExtent) _toggleAutoScroll(false);
  }

  @override
  void dispose() {
    _scrollTicker.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Uri get _musicSearch => Uri.https('music.yandex.ru', '/search', {
        'text': '${widget.song.artist} ${widget.song.title}'.trim(),
      });

  Future<void> _openMusic(Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // A launcher can be unavailable on some devices.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Не удалось открыть Яндекс Музыку')),
    );
  }

  void _showSongChords(List<String> chords) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (context) => FractionallySizedBox(
        heightFactor: .68,
        child: SafeArea(
          child: Column(
            children: [
              Text('Аккорды песни',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 136,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                  ),
                  itemCount: chords.length,
                  itemBuilder: (_, i) => ChordCard(name: chords[i]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chordLine(String text, TextStyle style) => Text.rich(
        TextSpan(
          children: [
            for (final match in RegExp(r'\s+|\S+').allMatches(text))
              if (ChordNotation.token.hasMatch(match[0]!))
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: Tooltip(
                    message: 'Схема аккорда ${match[0]}',
                    child: InkWell(
                      onTap: () => ChordCard.showFingering(context, match[0]!),
                      borderRadius: BorderRadius.circular(4),
                      child: Text(match[0]!, style: style),
                    ),
                  ),
                )
              else
                TextSpan(text: match[0]),
          ],
        ),
        style: style,
      );

  Widget _songControls({required bool hasChords, required bool loadingChords}) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 2, 12, 8),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: .72),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          _SongControlRow(
            label: hasChords
                ? 'Тональность'
                : loadingChords
                    ? 'Загружаем аккорды…'
                    : 'Текст без аккордов',
            value:
                hasChords ? '${_semitones >= 0 ? '+' : ''}$_semitones' : null,
            decreaseLabel: 'Понизить тональность',
            increaseLabel: 'Повысить тональность',
            onDecrease: () => setState(() => _semitones--),
            onIncrease: () => setState(() => _semitones++),
            trailing: Tooltip(
              message: 'Автопрокрутка',
              child: Switch(
                value: _autoScroll,
                activeThumbColor: AppColors.primary,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: EdgeInsets.zero,
                onChanged: _toggleAutoScroll,
              ),
            ),
          ),
          const Divider(height: 1, color: AppColors.divider),
          _SongControlRow(
            label: 'Скорость',
            value: '${_speedIndex + 1}',
            decreaseLabel: 'Замедлить прокрутку',
            increaseLabel: 'Ускорить прокрутку',
            onDecrease: _speedIndex == 0 ? null : () => _changeSpeed(-1),
            onIncrease: _speedIndex == _scrollSpeeds.length - 1
                ? null
                : () => _changeSpeed(1),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<FavoritesStore>();
    final isFavorite = favorites.isFavorite(widget.song);

    return StreamBuilder<SongDetails>(
      stream: _stream,
      builder: (context, snapshot) {
        final waiting = snapshot.connectionState == ConnectionState.waiting ||
            snapshot.connectionState == ConnectionState.active;
        final error = snapshot.error;
        final errorMessage = error is LicensedSongApiException
            ? error.message
            : error is ChordsApiException
                ? error.message
                : 'Не удалось открыть песню. Повторите попытку.';
        final backup = widget.repository.chordPreview(widget.song);
        final details = snapshot.data ?? backup;
        final chords = {
          for (final name in details?.chordsUsed ?? const <String>[])
            ChordTransposer.transposeLine(name, _semitones),
        }.toList();
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            titleSpacing: 4,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 17)),
                Text(
                  widget.song.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Найти в Яндекс Музыке',
                onPressed: () => _openMusic(_musicSearch),
                icon: SvgPicture.asset('lib/images/yandex_music_mark.svg',
                    width: 24, height: 24),
              ),
              IconButton(
                tooltip: 'Все аккорды песни',
                onPressed:
                    chords.isEmpty ? null : () => _showSongChords(chords),
                icon: const Icon(Icons.grid_on_rounded),
              ),
              IconButton(
                onPressed: () =>
                    favorites.toggle(widget.song, details: _latestDetails),
                icon: Icon(
                  isFavorite ? Icons.favorite : Icons.favorite_border,
                  color:
                      isFavorite ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
            ],
          ),
          body: Builder(
            builder: (context) {
              if (details == null) {
                return Center(
                    child: SingleChildScrollView(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                  if (waiting)
                    const LoadingView(height: 100)
                  else
                    ErrorView(
                        height: 180,
                        message: errorMessage,
                        onRetry: _reload),
                ])));
              }
              return Column(
                children: [
                  if (!details.hasText) ...[
                    if (waiting) const LinearProgressIndicator(minHeight: 2),
                    Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(children: [
                          Expanded(
                              child: Text(
                                  waiting
                                      ? 'Загружаем текст…'
                                      : snapshot.hasError
                                          ? '$errorMessage. Показаны аккорды.'
                                          : 'Текст недоступен. Показаны аккорды.',
                                  style: const TextStyle(
                                      color: AppColors.textSecondary))),
                          if (!waiting)
                            TextButton(
                                onPressed: _reload,
                                child: const Text('Повторить')),
                        ])),
                  ],
                  _songControls(
                    hasChords: chords.isNotEmpty,
                    loadingChords:
                        snapshot.connectionState == ConnectionState.active,
                  ),
                  Expanded(
                    child: SizedBox(
                      width: double.infinity,
                      child: Listener(
                        onPointerDown: (event) =>
                            _touchPointers.add(event.pointer),
                        onPointerUp: (event) => _releasePointer(event.pointer),
                        onPointerCancel: (event) =>
                            _releasePointer(event.pointer),
                        onPointerSignal: (_) => _deferAutoScroll(),
                        onPointerPanZoomStart: (event) =>
                            _touchPointers.add(event.pointer),
                        onPointerPanZoomEnd: (event) =>
                            _releasePointer(event.pointer),
                        child: SingleChildScrollView(
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: details.displayLines.map((line) {
                              final text = line.isChordLine
                                  ? ChordTransposer.transposeLine(
                                      line.text, _semitones)
                                  : line.text;
                              final style = TextStyle(
                                color: line.isChordLine
                                    ? AppColors.primary
                                    : AppColors.textPrimary,
                                fontWeight: line.isChordLine
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                fontFamily: 'Roboto',
                                fontSize: 16,
                                height: 1.55,
                              );
                              if (line.isChordLine)
                                return _chordLine(text, style);
                              return Text(text.isEmpty ? ' ' : text,
                                  style: style);
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _SongControlRow extends StatelessWidget {
  const _SongControlRow({
    required this.label,
    required this.value,
    required this.decreaseLabel,
    required this.increaseLabel,
    this.onDecrease,
    this.onIncrease,
    this.trailing,
  });

  final String label;
  final String? value;
  final String decreaseLabel;
  final String increaseLabel;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;
  final Widget? trailing;

  Widget _button(IconData icon, String tooltip, VoidCallback? onPressed) {
    return SizedBox.square(
      dimension: 44,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 21),
        color: AppColors.primary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 44,
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 14),
              ),
            ),
            if (value case final number?) ...[
              _button(Icons.remove_circle_outline_rounded, decreaseLabel,
                  onDecrease),
              SizedBox(
                width: 34,
                child: Center(
                  child: Text(
                    number,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              _button(
                  Icons.add_circle_outline_rounded, increaseLabel, onIncrease),
            ],
            SizedBox(width: 60, child: trailing),
          ],
        ),
      );
}
