import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/chord_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/song.dart';
import '../../data/repositories/songs_repository.dart';
import '../../data/services/favorites_store.dart';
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

class _SongDetailScreenState extends State<SongDetailScreen> {
  late Stream<SongDetails> _stream;
  final _scrollController = ScrollController();
  int _semitones = 0;
  bool _autoScroll = false;
  Timer? _autoScrollTimer;

  @override
  void initState() {
    super.initState();
    _stream = widget.repository.watchSong(widget.song);
  }

  bool _showChords = false;

  void _reload() {
    setState(() {
      _stream = widget.repository.watchSong(widget.song);
    });
  }

  void _toggleAutoScroll(bool value) {
    setState(() => _autoScroll = value);
    _autoScrollTimer?.cancel();
    if (value) {
      _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 60), (_) {
        if (!_scrollController.hasClients) return;
        final next = _scrollController.offset + 1;
        if (next >= _scrollController.position.maxScrollExtent) {
          _autoScrollTimer?.cancel();
          setState(() => _autoScroll = false);
          return;
        }
        _scrollController.jumpTo(next);
      });
    }
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  Uri? get _musicSearch {
    final path = Uri.tryParse(widget.song.link)?.pathSegments ?? const <String>[];
    if (path.length < 4 || path[0] != 'akkordi' || path[1] != 'korol_i_shut') {
      return null;
    }
    final title = switch (path[3]) {
      'kukla_kolduna' => 'Кукла колдуна',
      'lesnik' => 'Лесник',
      _ => null,
    };
    if (title == null) return null;
    return Uri.https('music.yandex.ru', '/search', {'text': 'Король и Шут $title'});
  }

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

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<FavoritesStore>();
    final isFavorite = favorites.isFavorite(widget.song);
    final musicSearch = _musicSearch;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.song.title, style: const TextStyle(fontSize: 17)),
            Text(
              widget.song.artist,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        bottom: musicSearch == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(42),
                child: TextButton.icon(
                  onPressed: () => _openMusic(musicSearch),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Найти в Яндекс Музыке'),
                ),
              ),
        actions: [
          IconButton(
            onPressed: () => favorites.toggle(widget.song),
            icon: Icon(
              isFavorite ? Icons.favorite : Icons.favorite_border,
              color: isFavorite ? AppColors.primary : AppColors.textSecondary,
            ),
          ),
        ],
      ),
      body: StreamBuilder<SongDetails>(
        stream: _stream,
        builder: (context, snapshot) {
          final waiting = snapshot.connectionState == ConnectionState.waiting;
          final backup = widget.repository.chordPreview(widget.song);
          final canSwitch =
              snapshot.data?.fromLyricsService == true && backup != null;
          final details =
              canSwitch && _showChords ? backup : snapshot.data ?? backup;
          if (details == null) {
            return Center(
                child: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (waiting)
                const LoadingView(height: 100)
              else
                ErrorView(
                    height: 180,
                    message: 'Текст и аккорды пока недоступны.',
                    onRetry: _reload),
            ])));
          }
          return Column(
            children: [
              if (snapshot.data == null) ...[
                if (waiting) const LinearProgressIndicator(minHeight: 2),
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      Expanded(
                          child: Text(
                              waiting
                                  ? 'Загружаем текст…'
                                  : 'Текст недоступен. Показаны аккорды.',
                              style: const TextStyle(
                                  color: AppColors.textSecondary))),
                      if (!waiting)
                        TextButton(
                            onPressed: _reload, child: const Text('Повторить')),
                    ])),
              ],
              if (canSwitch)
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (final mode in [false, true])
                    Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ChoiceChip(
                            label: Text(mode ? 'Все аккорды' : 'Текст'),
                            selected: _showChords == mode,
                            onSelected: (_) {
                              if (_scrollController.hasClients)
                                _scrollController.jumpTo(0);
                              setState(() => _showChords = mode);
                            })),
                ]),
              if (details.chordsUsed.isNotEmpty)
                SizedBox(
                  height: 144,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: details.chordsUsed.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final chord = ChordTransposer.transposeLine(
                        details.chordsUsed[index],
                        _semitones,
                      );
                      return SizedBox(
                          width: 104, child: ChordCard(name: chord));
                    },
                  ),
                ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    if (details.chordsUsed.isEmpty)
                      Expanded(
                          child: Text(
                              snapshot.connectionState == ConnectionState.active
                                  ? 'Загружаем аккорды…'
                                  : 'Текст без аккордов',
                              style: TextStyle(color: AppColors.textSecondary)))
                    else ...[
                      const Expanded(
                          child: Text('Тональность',
                              overflow: TextOverflow.ellipsis,
                              style:
                                  TextStyle(color: AppColors.textSecondary))),
                      IconButton(
                        onPressed: () => setState(() => _semitones--),
                        icon: const Icon(Icons.remove_circle_outline,
                            color: AppColors.primary),
                      ),
                      Text('${_semitones >= 0 ? '+' : ''}$_semitones',
                          style: const TextStyle(color: AppColors.textPrimary)),
                      IconButton(
                        onPressed: () => setState(() => _semitones++),
                        icon: const Icon(Icons.add_circle_outline,
                            color: AppColors.primary),
                      ),
                    ],
                    const SizedBox(width: 8),
                    const Tooltip(
                        message: 'Автопрокрутка',
                        child: Icon(Icons.vertical_align_bottom_rounded)),
                    Switch(
                      value: _autoScroll,
                      activeColor: AppColors.primary,
                      onChanged: _toggleAutoScroll,
                    ),
                  ],
                ),
              ),
              const Divider(color: AppColors.divider, height: 1),
              Expanded(
                child: SizedBox(
                  width: double.infinity,
                  child: SingleChildScrollView(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: details.lines.map((line) {
                          final text = line.isChordLine
                              ? ChordTransposer.transposeLine(
                                  line.text, _semitones)
                              : line.text;
                          return Text(
                            text.isEmpty ? ' ' : text,
                            style: TextStyle(
                              color: line.isChordLine
                                  ? AppColors.primary
                                  : AppColors.textPrimary,
                              fontWeight: line.isChordLine
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              fontFamily: 'Roboto',
                              fontSize: 15,
                              height: 1.5,
                            ),
                          );
                        }).toList(),
                      )),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
