import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../models/artist.dart';
import '../models/song.dart';
import '../models/song_search.dart';
import '../models/discovery.dart';
import '../services/chords_api_service.dart';
import '../services/lyrics_service.dart';
import '../services/song_cache.dart';
import '../services/song_api_client.dart';

/// Данные для разделов Главного экрана за один заход.
class HomeSnapshot {
  const HomeSnapshot({
    required this.artists,
    required this.collections,
    required this.songs,
    this.latest = const [],
    this.popularByPeriod = const {},
  });

  final Map<PopularPeriod, List<SongSummary>> popularByPeriod;
  final List<SongSummary> latest;
  final List<Artist> artists;
  final List<SongCollection> collections;
  final List<SongSummary> songs;
}

/// Каталог для просмотра/поиска, собранный на сервере при сборке веб-версии
/// (см. tool/build_catalog.dart) — названия, ссылки и обложки, без текста
/// песен. Загружается один раз и живёт в памяти на время сессии.
class _WebCatalog {
  _WebCatalog({
    required this.artists,
    required this.collections,
    required this.songs,
    required this.bySourceLink,
    required this.byId,
  });

  final List<Artist> artists;
  final List<SongCollection> collections;
  final List<SongSummary> songs;
  final Map<String, List<String>> bySourceLink;
  final Map<String, SongSummary> byId;
  List<SongSummary> section(String key) =>
      (bySourceLink[key] ?? const <String>[])
          .map((id) => byId[id])
          .whereType<SongSummary>()
          .toList();
}

/// Единая точка доступа к данным о песнях, исполнителях и подборках.
/// Экраны не знают, что за источник данных стоит за репозиторием.
class SongsRepository {
  SongsRepository({ChordsApiService? api, http.Client? httpClient})
      : _api = api ?? ChordsApiService(),
        _httpClient = httpClient ?? http.Client();

  final ChordsApiService _api;
  final http.Client _httpClient;

  static const _publishedCatalog =
      'https://maikberi.github.io/gitars_app/data/catalog.json';
  Uri get _catalogUri =>
      Uri.parse(kIsWeb ? 'data/catalog.json' : _publishedCatalog);

  String? _catalogImage(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return !kIsWeb && value.startsWith('data/')
        ? _catalogUri.resolve('../$value').toString()
        : value;
  }

  Future<_WebCatalog?>? _catalogFuture;
  final _anchors = <String, Map<String, String>>{};
  final _progressions = <String, List<String>>{};

  SongDetails? chordPreview(SongSummary song) {
    final rows = _progressions[song.id];
    if (rows == null || rows.isEmpty) return null;
    return SongDetails(summary: song, lines: [
      for (final row in rows) SongLine(text: row, isChordLine: true)
    ]);
  }

  /// URL SVG-диаграммы аккорда на amdm.ru. Судя по реальным ссылкам с их
  /// страницы песни, `#` в имени аккорда заменяется на `w`
  /// (например `C#m7` → `Cwm7_0.svg`); для обычных аккордов без диезов
  /// для редких аккордов вне локального справочника.
  static String chordDiagramUrl(String chordName) {
    final slug = chordName.replaceAll('#', 'w');
    return 'https://amdm.ru/cs/images/chords/svg/${slug}_0.svg';
  }

  /// Каталог загружается один раз за сессию. После ошибки возможен повтор.
  Future<_WebCatalog?> _loadCatalog() {
    return _catalogFuture ??= _fetchCatalog().then((value) {
      if (value == null) _catalogFuture = null;
      return value;
    });
  }

  Future<_WebCatalog?> _fetchCatalog({bool refresh = false}) async {
    try {
      final response = await _httpClient
          .get(_catalogUri.replace(
              queryParameters: refresh
                  ? {'v': DateTime.now().millisecondsSinceEpoch.toString()}
                  : null))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) return null;

      final json =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      Iterable<Map<String, dynamic>> rows(String key) =>
          (json[key] as List? ?? const []).whereType<Map<String, dynamic>>();
      final artists = [
        for (final row in rows('artists'))
          if (row['name'] case final String name)
            if (row['songsLink'] case final String link)
              Artist(
                  name: name,
                  songsLink: link,
                  imageUrl: _catalogImage(row['imageUrl'])),
      ];
      final collections = displayThemeCollections([
        for (final row in rows('collections'))
          if (row['title'] case final String title)
            if (row['link'] case final String link)
              SongCollection(
                  title: title,
                  link: link,
                  imageUrl: _catalogImage(row['imageUrl'])),
      ]);
      final artistImages = {
        for (final artist in artists) artist.name: artist.imageUrl
      };
      final photos = json['photos'] as Map? ?? {};
      final byId = <String, SongSummary>{};
      for (final row in rows('songs')) {
        final link = row['link'];
        final id = row['id'];
        final title = row['title'];
        final artist = row['artist'];
        if (link is! String ||
            id is! String ||
            title is! String ||
            artist is! String ||
            id.isEmpty ||
            title.trim().isEmpty ||
            link.trim().isEmpty) continue;
        final uri = Uri.tryParse(link);
        if (uri == null) continue;
        final slug = uri.pathSegments.skip(1).firstOrNull;
        byId.putIfAbsent(
            id,
            () => SongSummary(
                  id: id,
                  title: title,
                  artist: artist,
                  link: link,
                  imageUrl: _catalogImage(photos[slug]) ??
                      artistImages[artist] ??
                      _catalogImage(row['imageUrl']),
                ));
      }
      if (byId.isEmpty) return null;
      Map<String, List<String>> stringLists(String key) => {
            for (final entry in (json[key] as Map? ?? const {}).entries)
              if (entry.key is String && entry.value is List)
                entry.key as String:
                    (entry.value as List).whereType<String>().toList(),
          };
      final bySourceLink = stringLists('bySourceLink');
      _progressions
        ..clear()
        ..addAll(stringLists('progressions'));
      _anchors.clear();
      for (final entry in (json['anchors'] as Map? ?? const {}).entries) {
        if (entry.key is! String || entry.value is! Map) continue;
        _anchors[entry.key as String] = {
          for (final line in (entry.value as Map).entries)
            if (line.key is String && line.value is String)
              line.key as String: line.value as String,
        };
      }

      return _WebCatalog(
        artists: artists,
        collections: collections,
        songs: byId.values.toList(),
        bySourceLink: bySourceLink,
        byId: byId,
      );
    } catch (_) {
      return null;
    }
  }

  /// Данные для Главного экрана.
  Future<HomeSnapshot> fetchHomeSnapshot({bool refresh = false}) async {
    if (refresh) {
      final updated = await _fetchCatalog(refresh: true);
      if (updated != null) _catalogFuture = Future.value(updated);
    }
    final catalog = await _loadCatalog();
    if (catalog != null) {
      return HomeSnapshot(
        artists: catalog.artists,
        collections: catalog.collections,
        songs: catalog.section('popular'),
        latest: catalog.section('latest'),
        popularByPeriod: {
          for (final period in PopularPeriod.values)
            if (catalog.bySourceLink.containsKey(period.catalogKey))
              period: catalog.section(period.catalogKey),
        },
      );
    }

    final results = await Future.wait([
      fetchPopularArtists(),
      fetchThemeCollections(),
      fetchSongsPage(page: 1),
    ]);
    return HomeSnapshot(
      artists: results[0] as List<Artist>,
      collections: results[1] as List<SongCollection>,
      songs: results[2] as List<SongSummary>,
    );
  }

  Future<List<Artist>> fetchPopularArtists() async {
    final catalog = await _loadCatalog();
    if (catalog != null) return catalog.artists;
    return _api.fetchPopularArtists();
  }

  Future<List<SongCollection>> fetchThemeCollections() async {
    final catalog = await _loadCatalog();
    if (catalog != null) return catalog.collections;
    return displayThemeCollections(themeCollections);
  }

  /// Список песен: без [query] — общий каталог (на вебе — все песни из
  /// собранного каталога, единой страницей); с [query] — поиск по
  /// названию/исполнителю внутри каталога на вебе, либо живой поиск через
  /// amdm.ru на остальных платформах.
  Future<List<SongSummary>> fetchSongsPage(
      {required int page, String? query}) async {
    final catalog = await _loadCatalog();
    if (catalog != null) {
      if (page > 1) return const [];
      if (query == null || query.trim().isEmpty) return catalog.songs;
      final hits = searchSongs(catalog.songs, query);
      if (hits.isNotEmpty || query.trim().length < 3) return hits;
      // Запросы вне каталога можно найти через живой поиск.
      try {
        return await _api.fetchSongsPage(page: 1, query: query.trim());
      } on ChordsApiException {
        throw ChordsApiException(
            'В каталоге совпадений нет. Поиск на AmDm сейчас недоступен.');
      }
    }
    if (page > 1) return const [];
    return _api.fetchSongsPage(page: page, query: query);
  }

  Future<List<SongSummary>> fetchSongsFromLink(String link) async {
    final catalog = await _loadCatalog();
    if (catalog != null) {
      final ids = catalog.bySourceLink[link];
      if (ids != null) {
        return catalog.section(link);
      }
    }
    return _api.fetchSongsFromLink(link);
  }

  final _recent = <String, SongDetails>{};
  final _cache = SongCache();

  Future<SongDetails> fetchSongDetails(SongSummary song) =>
      watchSong(song).last;

  Stream<SongDetails> watchSong(SongSummary song) async* {
    final pinned = await _cache.read(song, pinned: true);
    final recent = _recent[song.id] ?? await _cache.read(song);
    final cached = pinned == null ||
            (recent != null && _songQuality(recent) > _songQuality(pinned))
        ? recent
        : pinned;
    if (cached != null) {
      yield cached;
      if (cached.chordsUsed.isNotEmpty && !cached.fromLyricsService) return;
    }
    final original = _api.fetchSongDetails(song).then((details) {
      if (!details.lines.any((line) => line.text.trim().isNotEmpty)) {
        throw ChordsApiException('В подборе нет текста или аккордов');
      }
      return details;
    });
    if (!kIsWeb) {
      try {
        final details = await original;
        if (cached == null || _songQuality(details) > _songQuality(cached)) {
          _remember(details);
          yield details;
        }
      } catch (_) {
        if (cached == null) rethrow;
      }
      return;
    }
    final lyrics = LyricsService(_httpClient)
        .find(song, _anchors[song.id] ?? const {})
        .then((lines) => lines == null
            ? null
            : SongDetails(
                summary: song, lines: lines, fromLyricsService: true));
    const apiUrl = String.fromEnvironment('SONG_API_URL');
    final endpoint = Uri.tryParse(apiUrl);
    yield* bestSong([
      if (endpoint != null &&
          endpoint.scheme == 'https' &&
          endpoint.host.isNotEmpty)
        SongApiClient(_httpClient, endpoint).fetch(song),
      original,
      lyrics,
    ], cached: cached)
        .map((song) {
      _remember(song);
      return song;
    });
  }

  void _remember(SongDetails details) {
    _recent[details.summary.id] = details;
    if (_recent.length > 50) _recent.remove(_recent.keys.first);
    unawaited(_cache.write(details));
  }

  /// Первые слова сразу видны, поздний подбор с аккордами заменяет их.
  static Stream<SongDetails> bestSong(List<Future<SongDetails?>> sources,
      {SongDetails? cached}) {
    final stream = StreamController<SongDetails>();
    if (sources.isEmpty)
      return cached == null
          ? Stream.error(ChordsApiException('Текст недоступен'))
          : const Stream.empty();
    var pending = sources.length;
    var score = cached == null ? 0 : _songQuality(cached);
    void accept(SongDetails? value) {
      if (stream.isClosed) return;
      if (value != null &&
          value.lines.any((l) => !l.isChordLine && l.text.trim().isNotEmpty)) {
        final valueRank = _songQuality(value);
        if (valueRank > score) {
          stream.add(value);
          score = valueRank;
        }
      }
      if (--pending == 0 || score == 3) {
        if (score == 0) stream.addError(ChordsApiException('Текст недоступен'));
        stream.close();
      }
    }

    for (final source in sources) {
      source.then(accept, onError: (_) => accept(null));
    }
    return stream.stream;
  }

  static int _songQuality(SongDetails value) => value.chordsUsed.isEmpty
      ? 1
      : value.fromLyricsService
          ? 2
          : 3;

  void dispose() {
    _api.dispose();
    _httpClient.close();
  }
}
