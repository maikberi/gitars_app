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

  int _filter = 0;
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

  Widget _cover(SongCollection item) {
    if (item.imageUrl?.startsWith('data/') == true) {
      return Image.network(item.imageUrl!,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const Icon(Icons.music_note_rounded));
    }
    final slug = Uri.parse(item.link).pathSegments.skip(1).firstOrNull;
    return Image.asset('lib/images/${themes[slug]?.$2 ?? 'pstol2'}.png',
        fit: BoxFit.cover);
  }

  static const _tabs = [
    ('Новинки', Icons.auto_awesome_rounded, 4),
    ('Популярные песни', Icons.trending_up_rounded, 3),
    ('Песни по тематике', Icons.collections_bookmark_outlined, 1),
    ('Популярные исполнители', Icons.people_alt_outlined, 2),
  ];

  Widget _top() => Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Column(children: [
        Row(children: [
          IconButton(
              tooltip: 'Профиль',
              onPressed: () => widget.selectTab(5),
              icon: const CircleAvatar(
                  radius: 16,
                  backgroundColor: Color(0xffbcaff8),
                  child: Text('Г',
                      style: TextStyle(
                          color: Colors.black, fontWeight: FontWeight.bold)))),
          Expanded(
              child: InkWell(
                  onTap: () => setState(() => _filter = 0),
                  child: const Text('Гитара',
                      style: TextStyle(
                          fontSize: 23, fontWeight: FontWeight.bold)))),
          IconButton(
              tooltip: 'Обновить каталог',
              onPressed: _reload,
              icon: const Icon(Icons.refresh_rounded)),
        ]),
        const SizedBox(height: 4),
        for (var row = 0; row < 2; row++)
          Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                for (final tab in _tabs.skip(row * 2).take(2))
                  Expanded(
                      child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Material(
                              color: _filter == tab.$3
                                  ? AppColors.primary
                                  : const Color(0xff303030),
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () => setState(() =>
                                      _filter = _filter == tab.$3 ? 0 : tab.$3),
                                  child: SizedBox(
                                      height: 47,
                                      child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10),
                                          child: Row(children: [
                                            Icon(tab.$2,
                                                size: 18,
                                                color: _filter == tab.$3
                                                    ? Colors.black
                                                    : AppColors.primary),
                                            const SizedBox(width: 7),
                                            Expanded(
                                                child: Text(tab.$1,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                        height: 1.12,
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: _filter == tab.$3
                                                            ? Colors.black
                                                            : Colors.white))),
                                          ]))))))),
              ])),
      ]));

  Widget _body(HomeSnapshot data) {
    final artists = data.artists;
    final quick = [
      if (_filter == 0)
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
      if (_filter == 0)
        _quick(
            'Аккорды',
            const ColoredBox(
                color: Color(0xff175e50),
                child: Icon(Icons.grid_view_rounded, color: Color(0xff79ffd6))),
            () => widget.selectTab(4)),
      for (final item in data.collections.take(6))
        _quick(item.title, _cover(item), () => _collection(item)),
    ];
    return Column(children: [
      if (_filter == 0)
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
      if (_filter == 1) ...[
        const SectionHeader(title: 'Песни по тематике'),
        GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            primary: false,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 240,
                mainAxisSpacing: 16,
                crossAxisSpacing: 14,
                childAspectRatio: .83),
            itemCount: data.collections.length,
            itemBuilder: (_, i) {
              final item = data.collections[i];
              return InkWell(
                  onTap: () => _collection(item),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                            child: SizedBox(
                                width: double.infinity,
                                child: ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: _cover(item)))),
                        const SizedBox(height: 8),
                        Text(item.title,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                      ]));
            }),
      ],
      if (_filter == 0 || _filter == 4) ...[
        SectionHeader(
            title: 'Новинки',
            actionLabel: _filter == 0 ? 'Все' : null,
            onAction: () => setState(() => _filter = 4)),
        for (final song
            in data.latest.take(_filter == 0 ? 4 : data.latest.length))
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SongTile(song: song, onTap: () => _openSong(song))),
        const SizedBox(height: 16),
      ],
      if (_filter == 0 || _filter == 2) ...[
        SectionHeader(
            title: 'Исполнители',
            actionLabel: _filter == 0 ? 'Все' : null,
            onAction: () => setState(() => _filter = 2)),
        if (_filter == 0)
          SizedBox(
              height: 146,
              child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: artists.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (_, i) =>
                      SizedBox(width: 106, child: _artist(artists[i], i))))
        else
          GridView.builder(
              shrinkWrap: true,
              primary: false,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 150,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 10,
                  childAspectRatio: .7),
              itemCount: artists.length,
              itemBuilder: (_, i) => _artist(artists[i], i)),
        const SizedBox(height: 16),
      ],
      if (_filter == 0 || _filter == 3) ...[
        SectionHeader(
            title: 'Популярные песни',
            actionLabel: _filter == 0 ? 'Все' : null,
            onAction: () => setState(() => _filter = 3)),
        for (final song
            in data.songs.take(_filter == 0 ? 10 : data.songs.length))
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SongTile(song: song, onTap: () => _openSong(song))),
      ]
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
                        child: ListView(key: ValueKey(_filter), children: [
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
