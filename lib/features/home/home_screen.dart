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
  const HomeScreen({
    super.key,
    required this.repository,
    required this.selectTab,
  });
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
        builder: (_) =>
            SongDetailScreen(song: song, repository: widget.repository),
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
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: body,
        ),
      ),
    );
  }

  void _favorites() => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('Избранное')),
            body:
                SongsScreen(repository: widget.repository, favoritesOnly: true),
          ),
        ),
      );
  void _collection(SongCollection item) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CollectionSongsScreen(
            title: item.title,
            link: item.link,
            repository: widget.repository,
          ),
        ),
      );

  Widget _quick(String title, IconData icon, Color accent, VoidCallback tap) =>
      Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.primary.withValues(alpha: .18)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: accent, size: 18),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _search() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Material(
          color: const Color(0xff14254c),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: AppColors.primary.withValues(alpha: .43)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SearchScreen(repository: widget.repository),
              ),
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 15, vertical: 15),
              child: Row(
                children: [
                  Icon(Icons.search_rounded,
                      color: AppColors.primary, size: 23),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Песня, исполнитель или аккорд',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary),
                    ),
                  ),
                  SizedBox(width: 6),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.textSecondary,
                    size: 17,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _cover(SongCollection item, BoxFit fit) {
    if (item.imageUrl?.startsWith('data/') == true) {
      return Image.network(
        item.imageUrl!,
        fit: fit,
        errorBuilder: (_, __, ___) => const Icon(Icons.music_note_rounded),
      );
    }
    final slug = Uri.parse(item.link).pathSegments.skip(1).firstOrNull;
    return Image.asset(
      'lib/images/${themes[slug]?.$2 ?? 'pstol2'}.png',
      fit: fit,
    );
  }

  Widget _top() => Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Профиль',
              onPressed: () => widget.selectTab(4),
              icon: const CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.primary,
                child: Text(
                  'Г',
                  style: TextStyle(
                    color: AppColors.onPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Обновить каталог',
              onPressed: _reload,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
      );

  Widget _songTile(SongSummary song) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: SongTile(song: song, onTap: () => _openSong(song)),
      );

  Widget _songPreview(
    String title,
    List<SongSummary> songs, {
    Widget? fullList,
  }) =>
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
                  ),
            ),
          ),
          for (final song in songs.take(4)) _songTile(song),
          const SizedBox(height: 22),
        ],
      );

  Widget _popularList(Map<PopularPeriod, List<SongSummary>> rankings) {
    var selected = PopularPeriod.allTime;
    return StatefulBuilder(
      builder: (context, setPeriod) {
        final songs = rankings[selected] ?? const <SongSummary>[];
        return Column(
          children: [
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
          ],
        );
      },
    );
  }

  Widget _browseCard(
    String title,
    VoidCallback onTap,
    Widget Function(BoxFit) image,
  ) =>
      Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(19),
          side: BorderSide(color: AppColors.primary.withValues(alpha: .20)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Opacity(opacity: .28, child: image(BoxFit.cover)),
                    Padding(
                      padding: const EdgeInsets.all(6),
                      child: image(BoxFit.contain),
                    ),
                  ],
                ),
              ),
              Container(
                decoration: const BoxDecoration(
                    gradient: LinearGradient(
                        colors: [Color(0xff16264d), Color(0xff111934)])),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _themeCard(SongCollection item) => Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.primary.withValues(alpha: .18)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _collection(item),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(7, 7, 7, 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Opacity(
                            opacity: .21, child: _cover(item, BoxFit.cover)),
                        _cover(item, BoxFit.contain),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 8, 9, 9),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 17,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget _artistCover(Artist artist, BoxFit fit) {
    final localPortrait = portraits[artist.name];
    Widget fallback() => localPortrait == null
        ? const Center(child: Icon(Icons.person_rounded, size: 48))
        : Image.asset('lib/images/$localPortrait.png', fit: fit);
    final url = artist.imageUrl;
    return artist.name == 'Король и Шут' || url == null
        ? fallback()
        : Image.network(
            withCorsProxyIfWeb(url),
            fit: fit,
            errorBuilder: (_, __, ___) => fallback(),
          );
  }

  Widget _themes(List<SongCollection> collections) => Column(
        children: [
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
              ),
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: GridView.count(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                shrinkWrap: true,
                primary: false,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final collection in collections.take(8))
                    _themeCard(collection),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
        ],
      );

  Widget _artists(List<Artist> artists) => Column(
        children: [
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
              ),
            ),
          ),
          _BrowseCarousel(
            key: ValueKey(artists.take(8).length),
            label: 'Популярные исполнители',
            height: 224,
            itemCount: artists.take(8).length,
            cardBuilder: (index) {
              final artist = artists[index];
              return _browseCard(
                artist.name,
                () => _openArtist(artist),
                (fit) => _artistCover(artist, fit),
              );
            },
          ),
          const SizedBox(height: 16),
        ],
      );

  Widget _body(HomeSnapshot data) {
    final themeLinks = data.collections.map((item) => item.link).toSet();
    final artists = data.artists
        .where((artist) => !themeLinks.contains(artist.songsLink))
        .toList();
    final featuredIndex = artists.indexWhere(
      (artist) => artist.songsLink.contains('/akkordi/korol_i_shut/'),
    );
    if (featuredIndex > 0) {
      artists.insert(0, artists.removeAt(featuredIndex));
    }
    return Column(
      children: [
        _search(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: _quick(
                  'Избранное',
                  Icons.favorite_rounded,
                  const Color(0xffc5a7f7),
                  _favorites,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _quick(
                  'Аккорды',
                  Icons.grid_view_rounded,
                  AppColors.primary,
                  () => widget.selectTab(3),
                ),
              ),
            ],
          ),
        ),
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
      ],
    );
  }

  Widget _artist(Artist artist, int index) {
    final photo = portraits[artist.name];
    const colors = [
      Color(0xff214780),
      Color(0xff504270),
      Color(0xff35428a),
      Color(0xff334e77),
    ];
    return InkWell(
      onTap: () => _openArtist(artist),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: CircleAvatar(
              backgroundColor: colors[index % 4],
              foregroundImage: artist.imageUrl == null
                  ? null
                  : NetworkImage(withCorsProxyIfWeb(artist.imageUrl!)),
              onForegroundImageError:
                  artist.imageUrl == null ? null : (_, __) {},
              backgroundImage:
                  photo == null ? null : AssetImage('lib/images/$photo.png'),
              child: photo == null
                  ? Text(
                      artist.name.characters.first,
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 7),
          Flexible(
            child: Text(
              artist.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-.42, -1.06),
            radius: 1.08,
            stops: [0, .43, 1],
            colors: [
              Color(0xff252479),
              Color(0xff121c49),
              AppColors.background,
            ],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.only(
                          bottom: MediaQuery.paddingOf(context).bottom),
                      children: [
                        _top(),
                        FutureBuilder<HomeSnapshot>(
                          future: _snapshotFuture,
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return ErrorView(
                                message: 'Не удалось загрузить каталог',
                                onRetry: _reload,
                              );
                            }
                            return snapshot.hasData
                                ? _body(snapshot.data!)
                                : const LoadingView();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _BrowseCarousel extends StatefulWidget {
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
  late final _firstPage = widget.itemCount > 1 ? widget.itemCount * 1000 : 0;
  late final _controller = PageController(
    viewportFraction: .92,
    initialPage: _firstPage,
    keepPage: false,
  );
  int _selected = 0;

  void _onPageChanged(int page) {
    setState(() => _selected = page % widget.itemCount);
    if (page == 0 && _firstPage > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.hasClients && _controller.page == 0) {
          _controller.jumpToPage(_firstPage);
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final previewCount = widget.itemCount;
    final selected = _selected;
    return Column(
      children: [
        SizedBox(
          height: widget.height,
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              dragDevices: {
                ...ScrollConfiguration.of(context).dragDevices,
                PointerDeviceKind.mouse,
              },
            ),
            child: PageView.builder(
              controller: _controller,
              itemCount: previewCount > 1 ? null : previewCount,
              onPageChanged: _onPageChanged,
              itemBuilder: (_, index) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: widget.cardBuilder(index % previewCount),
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
      ],
    );
  }
}
