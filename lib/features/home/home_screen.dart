import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import '../../data/models/artist.dart';
import '../../data/models/song.dart';
import '../../data/repositories/songs_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/cors_proxy.dart';
import '../../data/models/discovery.dart';
import '../../core/widgets/song_tile.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/state_views.dart';
import '../collections/collection_songs_screen.dart';
import '../search/search_screen.dart';
import '../song_detail/song_detail_screen.dart';
import '../songs/songs_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen(
      {super.key, required this.repository, required this.selectTab});
  final ValueChanged<int> selectTab;

  final SongsRepository repository;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<HomeSnapshot> _snapshotFuture;

  @override
  void initState() {
    super.initState();
    _snapshotFuture = widget.repository.fetchHomeSnapshot();
  }

  void _reload() {
    setState(() {
      _snapshotFuture = widget.repository.fetchHomeSnapshot(refresh: true);
    });
  }

  void _openSong(SongSummary song) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SongDetailScreen(
          song: song,
          repository: widget.repository,
        ),
      ),
    );
  }

  void _openArtist(Artist artist) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CollectionSongsScreen(
          title: artist.name,
          link: artist.songsLink,
          repository: widget.repository,
        ),
      ),
    );
  }

  void _openSection(String title, Widget body) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(appBar: AppBar(title: Text(title)), body: body),
    ));
  }

  void _favorites() => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('Избранное')),
              body: SongsScreen(
                  repository: widget.repository, favoritesOnly: true))));
  void _collection(SongCollection item) => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => CollectionSongsScreen(
              title: item.title,
              link: item.link,
              repository: widget.repository)));

  Widget _quick(String title, Widget cover, VoidCallback tap) {
    return Material(
        color: Colors.white.withValues(alpha: .105),
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
            onTap: tap,
            child: Row(children: [
              AspectRatio(aspectRatio: 1, child: cover),
              const SizedBox(width: 9),
              Expanded(
                  child: Text(title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700))),
              const SizedBox(width: 4),
            ])));
  }

  Widget _cover(SongCollection item, BoxFit fit) {
    if (item.imageUrl?.startsWith('data/') == true) {
      return Image.network(item.imageUrl!,
          fit: fit,
          errorBuilder: (_, __, ___) => const Icon(Icons.music_note_rounded));
    }
    final slug = Uri.parse(item.link).pathSegments.skip(1).firstOrNull;
    return Image.asset('lib/images/${themes[slug]?.$2 ?? 'pstol2'}.png',
        fit: fit);
  }

  Widget _top() => Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        child: Row(children: [
          IconButton(
            tooltip: 'Профиль',
            onPressed: () => widget.selectTab(5),
            icon: const CircleAvatar(
              radius: 16,
              backgroundColor: Color(0xffbcaff8),
              child: Text('Г',
                  style: TextStyle(
                      color: Colors.black, fontWeight: FontWeight.bold)),
            ),
          ),
          const Expanded(
              child: Text('Гитара',
                  style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold))),
          IconButton(
            tooltip: 'Обновить каталог',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ]),
      );

  Widget _songTile(SongSummary song) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: SongTile(song: song, onTap: () => _openSong(song)),
      );

  Widget _songPreview(String title, List<SongSummary> songs,
          {Widget? fullList}) =>
      Column(
        children: [
          SectionHeader(
            title: title,
            actionLabel: 'Все',
            onAction: () => _openSection(
                title,
                fullList ??
                    ListView.builder(
                      itemCount: songs.length,
                      itemBuilder: (_, index) => _songTile(songs[index]),
                    )),
          ),
          for (final song in songs.take(4)) _songTile(song),
          const SizedBox(height: 22),
        ],
      );

  Widget _popularList(Map<PopularPeriod, List<SongSummary>> rankings) {
    var selected = PopularPeriod.allTime;
    return StatefulBuilder(builder: (context, setPeriod) {
      final songs = rankings[selected] ?? const <SongSummary>[];
      return Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final period in PopularPeriod.values)
                ChoiceChip(
                  label: Text(period.label),
                  selected: selected == period,
                  showCheckmark: false,
                  onSelected: (_) => setPeriod(() => selected = period),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            key: ValueKey(selected),
            itemCount: songs.length,
            itemBuilder: (_, index) => _songTile(songs[index]),
          ),
        ),
      ]);
    });
  }

  Widget _browseCard(
          String title, VoidCallback onTap, Widget Function(BoxFit) image,
          {int titleLines = 1}) =>
      Material(
        color: const Color(0xff282828),
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Stack(fit: StackFit.expand, children: [
                Opacity(opacity: .28, child: image(BoxFit.cover)),
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: image(BoxFit.contain),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Text(title,
                  maxLines: titleLines,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ]),
        ),
      );

  Widget _themeCard(SongCollection item) => _browseCard(
      item.title, () => _collection(item), (fit) => _cover(item, fit),
      titleLines: 2);

  Widget _artistCover(Artist artist, BoxFit fit) {
    final localPortrait = portraits[artist.name];
    Widget fallback() => localPortrait == null
        ? const Center(child: Icon(Icons.person_rounded, size: 48))
        : Image.asset('lib/images/$localPortrait.png', fit: fit);
    final url = artist.imageUrl;
    return url == null
        ? fallback()
        : Image.network(
            withCorsProxyIfWeb(url),
            fit: fit,
            errorBuilder: (_, __, ___) => fallback(),
          );
  }

  Widget _themes(List<SongCollection> collections) => Column(children: [
        SectionHeader(
          title: 'Песни по тематике',
          actionLabel: 'Все',
          onAction: () => _openSection(
              'Песни по тематике',
              GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 300,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                ),
                itemCount: collections.length,
                itemBuilder: (_, index) => _themeCard(collections[index]),
              )),
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: LayoutBuilder(builder: (context, constraints) {
              const gap = 10.0;
              const pagePadding = 10.0;
              const pageSize = 4;
              final preview = collections.take(8).toList();
              final tileSize =
                  (constraints.maxWidth * _BrowseCarousel.viewportFraction -
                          pagePadding -
                          gap) /
                      2;
              return _BrowseCarousel(
                key: const PageStorageKey('theme-carousel'),
                label: 'Тематические подборки',
                height: tileSize * 2 + gap,
                itemCount: (preview.length + pageSize - 1) ~/ pageSize,
                cardBuilder: (index) {
                  final page =
                      preview.skip(index * pageSize).take(pageSize).toList();
                  return Column(
                    children: [
                      for (var start = 0; start < page.length; start += 2) ...[
                        if (start > 0) const SizedBox(height: gap),
                        Row(children: [
                          for (var cell = start;
                              cell < page.length && cell < start + 2;
                              cell++) ...[
                            if (cell > start) const SizedBox(width: gap),
                            Expanded(
                                child: AspectRatio(
                              key: ValueKey(page[cell].link),
                              aspectRatio: 1,
                              child: _themeCard(page[cell]),
                            )),
                          ],
                          if (start + 1 == page.length) ...[
                            const SizedBox(width: gap),
                            const Spacer(),
                          ],
                        ]),
                      ],
                    ],
                  );
                },
              );
            }),
          ),
        ),
        const SizedBox(height: 22),
      ]);

  Widget _artists(List<Artist> artists) => Column(children: [
        SectionHeader(
          title: 'Популярные исполнители',
          actionLabel: 'Все',
          onAction: () => _openSection(
              'Популярные исполнители',
              GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 150,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 10,
                  childAspectRatio: .7,
                ),
                itemCount: artists.length,
                itemBuilder: (_, index) => _artist(artists[index], index),
              )),
        ),
        _BrowseCarousel(
          key: const PageStorageKey('artist-carousel'),
          label: 'Популярные исполнители',
          height: 224,
          itemCount: artists.take(8).length,
          cardBuilder: (index) {
            final artist = artists[index];
            return _browseCard(artist.name, () => _openArtist(artist),
                (fit) => _artistCover(artist, fit));
          },
        ),
        const SizedBox(height: 16),
      ]);

  Widget _body(HomeSnapshot data) {
    final themeLinks = data.collections.map((item) => item.link).toSet();
    final artists = data.artists
        .where((artist) => !themeLinks.contains(artist.songsLink))
        .toList();
    final quick = [
      _quick(
          'Избранное',
          const DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xff4212dd), Color(0xffb6d8cf)])),
              child: Icon(Icons.favorite_rounded, color: Colors.white)),
          _favorites),
      _quick(
          'Аккорды',
          const ColoredBox(
              color: Color(0xff175e50),
              child: Icon(Icons.grid_view_rounded, color: Color(0xff79ffd6))),
          () => widget.selectTab(4)),
    ];
    return Column(children: [
      Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Material(
              color: const Color(0xff282828),
              borderRadius: BorderRadius.circular(28),
              child: InkWell(
                  borderRadius: BorderRadius.circular(28),
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) =>
                              SearchScreen(repository: widget.repository))),
                  child: const Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(children: [
                        Icon(Icons.search_rounded, size: 23),
                        SizedBox(width: 10),
                        Expanded(
                            child: Text('Песня, исполнитель или аккорд',
                                style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 14))),
                      ]))))),
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GridView.count(
              crossAxisCount: MediaQuery.sizeOf(context).width > 720 ? 4 : 2,
              shrinkWrap: true,
              primary: false,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              mainAxisExtent: 55,
              children: quick)),
      const SizedBox(height: 22),
      if (artists.isNotEmpty) _artists(artists),
      if (data.songs.isNotEmpty)
        _songPreview(
          'Популярные песни',
          data.songs,
          fullList: data.popularByPeriod.isEmpty
              ? null
              : _popularList(data.popularByPeriod),
        ),
      if (data.collections.isNotEmpty) _themes(data.collections),
      if (data.latest.isNotEmpty) _songPreview('Новинки', data.latest),
    ]);
  }

  Widget _artist(Artist artist, int index) {
    final photo = portraits[artist.name];
    const colors = [
      Color(0xff295d51),
      Color(0xff504270),
      Color(0xff73432c),
      Color(0xff334e77)
    ];
    return InkWell(
        onTap: () => _openArtist(artist),
        child: Column(children: [
          AspectRatio(
              aspectRatio: 1,
              child: CircleAvatar(
                  backgroundColor: colors[index % 4],
                  foregroundImage: artist.imageUrl == null
                      ? null
                      : NetworkImage(withCorsProxyIfWeb(artist.imageUrl!)),
                  onForegroundImageError:
                      artist.imageUrl == null ? null : (_, __) {},
                  backgroundImage: photo == null
                      ? null
                      : AssetImage('lib/images/$photo.png'),
                  child: photo == null
                      ? Text(artist.name.characters.first,
                          style: const TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.bold,
                              color: Colors.white))
                      : null)),
          const SizedBox(height: 7),
          Flexible(
              child: Text(artist.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600))),
        ]));
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
      decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomCenter,
              stops: [
            0,
            .42,
            1
          ],
              colors: [
            Color(0xff332440),
            AppColors.background,
            AppColors.background
          ])),
      child: SafeArea(
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 880),
                  child: Column(children: [
                    Expanded(
                        child: ListView(children: [
                      _top(),
                      FutureBuilder<HomeSnapshot>(
                          future: _snapshotFuture,
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return ErrorView(
                                  message: 'Не удалось загрузить каталог',
                                  onRetry: _reload);
                            }
                            return snapshot.hasData
                                ? _body(snapshot.data!)
                                : const LoadingView();
                          })
                    ])),
                  ])))));
}

class _BrowseCarousel extends StatefulWidget {
  static const viewportFraction = .82;

  const _BrowseCarousel({
    super.key,
    required this.label,
    required this.height,
    required this.itemCount,
    required this.cardBuilder,
  });

  final String label;
  final double height;
  final int itemCount;
  final Widget Function(int index) cardBuilder;

  @override
  State<_BrowseCarousel> createState() => _BrowseCarouselState();
}

class _BrowseCarouselState extends State<_BrowseCarousel> {
  final _controller =
      PageController(viewportFraction: _BrowseCarousel.viewportFraction);
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final previewCount = widget.itemCount;
    final selected = _page.clamp(0, previewCount - 1);
    return Column(children: [
      SizedBox(
        height: widget.height,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            dragDevices: {
              ...ScrollConfiguration.of(context).dragDevices,
              PointerDeviceKind.mouse
            },
          ),
          child: PageView.builder(
            controller: _controller,
            itemCount: previewCount,
            onPageChanged: (index) => setState(() => _page = index),
            itemBuilder: (_, index) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: widget.cardBuilder(index),
            ),
          ),
        ),
      ),
      if (previewCount > 1)
        Semantics(
          label: '${widget.label}, ${selected + 1} из $previewCount',
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var index = 0; index < previewCount; index++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: selected == index ? 16 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: selected == index
                          ? AppColors.primary
                          : Colors.white30,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          ),
        ),
    ]);
  }
}
