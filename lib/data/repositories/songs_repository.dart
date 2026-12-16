import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../models/artist.dart';
import '../models/song.dart';
import '../models/song_search.dart';
import '../models/discovery.dart';
import '../services/chords_api_service.dart';
import '../services/lyrics_service.dart';

/// Данные для трёх горизонтальных секций Главного экрана за один заход.
class HomeSnapshot {
  const HomeSnapshot({
    required this.artists,
    required this.collections,
    required this.songs,
  });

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
  });

  final List<Artist> artists;
  final List<SongCollection> collections;
  final List<SongSummary> songs;
  final Map<String, List<String>> bySourceLink;
}

/// Единая точка доступа к данным о песнях, исполнителях и подборках.
/// Экраны не знают, что за источник данных стоит за репозиторием.
class SongsRepository {
  SongsRepository({ChordsApiService? api, http.Client? httpClient})
      : _api = api ?? ChordsApiService(),
        _httpClient = httpClient ?? http.Client();

  final ChordsApiService _api;
  final http.Client _httpClient;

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

  /// Каталог `data/catalog.json` — статический файл на том же домене, что
  /// и само приложение (собран GitHub Actions прямо с amdm.ru на сервере,
  /// см. tool/build_catalog.dart), поэтому грузится без CORS и без прокси.
  /// Запрашивается один раз за сессию и переиспользуется. Возвращает null,
  /// если файла нет (например, локальный `flutter run -d chrome`) — тогда
  /// вызывающий код идёт в живой запрос через ChordsApiService.
  Future<_WebCatalog?> _loadCatalog() {
    if (!kIsWeb) return Future.value(null);
    return _catalogFuture ??= _fetchCatalog().then((value) {
      if (value == null) _catalogFuture = null;
      return value;
    });
  }

  Future<_WebCatalog?> _fetchCatalog() async {
    try {
      final response = await _httpClient
          .get(Uri.parse('data/catalog.json'))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) return null;

      final json =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      for (final entry in (json['anchors'] as Map? ?? {}).entries) {
        _anchors[entry.key as String] =
            (entry.value as Map).cast<String, String>();
      }
      for (final entry in (json['progressions'] as Map? ?? {}).entries) {
        _progressions[entry.key as String] =
            (entry.value as List).cast<String>();
      }
      final artists = (json['artists'] as List).map((raw) {
        final map = raw as Map<String, dynamic>;
        return Artist(
          name: map['name'] as String,
          songsLink: map['songsLink'] as String,
          imageUrl: map['imageUrl'] as String?,
        );
      }).toList();
      final collections = (json['collections'] as List).map((raw) {
        final map = raw as Map<String, dynamic>;
        return SongCollection(
          title: map['title'] as String,
          link: map['link'] as String,
          imageUrl: map['imageUrl'] as String?,
        );
      }).toList();
      final photos = {
        for (final a in artists)
          if (a.imageUrl != null) a.name: a.imageUrl
      };
      final songs = (json['songs'] as List).map((raw) {
        final map = raw as Map<String, dynamic>;
        map['imageUrl'] = photos[map['artist']] ?? map['imageUrl'];
        return SongSummary.fromJson(map);
      }).toList();
      // Одинаковые названия на AmDm часто представлены десятком версий.
      // Сначала показываем версию с доступными аккордами.
      final unique = <String, SongSummary>{};
      for (final song in songs) {
        final key = '${song.artist}\n${song.title}'.toLowerCase();
        if (!unique.containsKey(key) || _progressions.containsKey(song.id)) {
          unique[key] = song;
        }
      }
      final bySourceLink = (json['bySourceLink'] as Map<String, dynamic>).map(
        (key, value) => MapEntry(key, (value as List).cast<String>()),
      );

      if (artists.isEmpty && collections.isEmpty && songs.isEmpty) return null;
      return _WebCatalog(
        artists: artists,
        collections: collections,
        songs: unique.values.toList(),
        bySourceLink: bySourceLink,
      );
    } catch (_) {
      return null;
    }
  }

  /// Данные для Главного экрана.
  Future<HomeSnapshot> fetchHomeSnapshot() async {
    final catalog = await _loadCatalog();
    if (catalog != null) {
      final popularIds = {
        ..._progressions.keys.where(
            (key) => key.contains('/korol_i_shut/') || key.contains('/splin/')),
        ..._progressions.keys,
        ...?catalog.bySourceLink['popular']
      };
      final byId = {for (final s in catalog.songs) s.id: s};
      final popular =
          popularIds.map((id) => byId[id]).whereType<SongSummary>().toList();
      return HomeSnapshot(
        artists: catalog.artists,
        collections: catalog.collections,
        songs: popular,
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
    return themeCollections;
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
        final byId = {for (final s in catalog.songs) s.id: s};
        return ids.map((id) => byId[id]).whereType<SongSummary>().toList();
      }
    }
    return _api.fetchSongsFromLink(link);
  }

  /// Текст и аккорды конкретной песни всегда запрашиваются вживую — в
  /// статический каталог они намеренно не попадают (см. комментарий в
  /// tool/build_catalog.dart).
  final _recent = <String, SongDetails>{};

  Future<SongDetails> fetchSongDetails(SongSummary song) async {
    final cached = _recent[song.link];
    if (cached != null) return cached;
    final details =
        kIsWeb ? await _webDetails(song) : await _api.fetchSongDetails(song);
    _recent[song.link] = details;
    if (_recent.length > 50) _recent.remove(_recent.keys.first);
    return details;
  }

  Future<SongDetails> _webDetails(SongSummary song) async {
    // Сначала пробуем получить исходный подбор со встроенными аккордами.
    // При недоступности прокси не задерживаем показ найденного текста.
    final original = _api
        .fetchSongDetails(song)
        .then<SongDetails?>((d) => d, onError: (_) => null);
    final lyrics = LyricsService(_httpClient)
        .find(song, _anchors[song.id] ?? const {})
        .then<SongDetails?>(
            (lines) => lines == null
                ? null
                : SongDetails(
                    summary: song, lines: lines, fromLyricsService: true),
            onError: (_) => null);
    final first = await Future.any([original, lyrics]);
    if (first != null && !first.fromLyricsService) return first;
    final source = await original.timeout(const Duration(milliseconds: 450),
        onTimeout: () => null);
    if (source != null) return source;
    final fallback = first ?? await lyrics;
    if (fallback != null) return fallback;
    final last = await original;
    if (last != null) return last;
    throw ChordsApiException('Текст песни сейчас недоступен');
  }

  void dispose() {
    _api.dispose();
    _httpClient.close();
  }
}
