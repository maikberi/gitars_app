// Серверный скрипт сборки (запускается `dart run` в GitHub Actions,
// не входит в само приложение). Собирает каталог для просмотра —
// исполнителей, тематические подборки и списки их песен (только
// названия/ссылки/обложки, БЕЗ текста песен) — прямо с amdm.ru, пока
// сборка идёт на сервере (там нет браузерных ограничений CORS).
// Результат кладётся в web/data/catalog.json и подключается
// flutter build web как обычный статический файл.
//
// Почему без текста: кэшировать и публично раздавать статическим файлом
// сами тексты песен (а не только их названия) означало бы держать
// объёмную копию чужого контента на открытом URL — в отличие от
// разового запроса "на просмотр одной песни", это уже похоже на
// раздачу базы данных. Поэтому текст+аккорды конкретной песни
// приложение по-прежнему запрашивает у amdm.ru в момент, когда
// пользователь её открывает (см. ChordsApiService).
//
// Чистый Dart, без Flutter.

import 'dart:convert';
import 'dart:io';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;

import 'package:gitars_app/data/models/song.dart';
import 'package:gitars_app/data/models/discovery.dart';
import 'package:gitars_app/data/models/artist.dart';
import 'package:gitars_app/data/services/amdm_parser.dart';

Future<void> main() async {
  final client = http.Client();
  try {
    Future<Document> page(String path) =>
        _getDoc(client, AmdmParser.baseUrl + path);
    final ranked = AmdmParser.directory(await page('/chords/'));
    final thematic = AmdmParser.directory(await page('/akkordi/tematika/'));
    final latest = AmdmParser.feed(await page('/akkordi/'));
    const popularPath = '/akkordi/popular/';
    final popularDoc = await page(popularPath);
    final popular = AmdmParser.feed(popularDoc);
    final popularUri = Uri.parse(AmdmParser.baseUrl + popularPath);
    final popularPages = <PopularPeriod, Uri>{PopularPeriod.today: popularUri};
    String normalizeLabel(String text) => text
        .toLowerCase()
        .replaceAll('ё', 'е')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    for (final link in popularDoc.querySelectorAll('a[href]')) {
      final uri = popularUri.resolve(link.attributes['href']!);
      if (uri.scheme != popularUri.scheme || uri.origin != popularUri.origin) {
        continue;
      }
      for (final period in PopularPeriod.values) {
        if (normalizeLabel(link.text) == normalizeLabel(period.label)) {
          popularPages[period] = uri;
        }
      }
    }
    final rankings = <PopularPeriod, List<SongSummary>>{};
    for (final period in PopularPeriod.values) {
      final uri = popularPages[period];
      if (uri == null) {
        throw StateError(
            'Missing popularity period ${period.name}: ${popularDoc.querySelectorAll('a[href]').where((link) => link.text.contains('дней') || link.text.contains('время')).map((link) => '${link.text.trim()}=${link.attributes['href']}').toList()}');
      }
      final songs = uri == popularUri
          ? popular
          : AmdmParser.feed(await _getDoc(client, uri.toString()));
      if (songs.isEmpty) throw StateError('Empty popularity ranking: $uri');
      rankings[period] = songs;
      stdout.writeln('POPULAR ${period.name} $uri ${songs.length}');
    }
    stdout.writeln(
        'FEED latest=${latest.length} popular=${popular.length} themes=${thematic.length} artists=${ranked.length}');
    if ([ranked, thematic, latest, popular].any((items) => items.isEmpty)) {
      throw StateError('One of the four feeds is empty');
    }
    String slugOf(Artist a) => Uri.parse(a.songsLink).pathSegments[1];
    final sources = {
      for (final artist in ranked) slugOf(artist): artist.name,
      for (final item in thematic) slugOf(item): item.name,
      for (final artist in artistNames.entries)
        if (!ranked.any((a) => slugOf(a) == artist.key) &&
            !thematic.any((a) => slugOf(a) == artist.key))
          artist.key: artist.value,
      for (final slug in themes.keys)
        if (!thematic.any((a) => slugOf(a) == slug) &&
            !ranked.any((a) => slugOf(a) == slug))
          slug: themes[slug]!.$1,
    };
    final photos = <String, String>{};
    final artists = <Artist>[];
    final collections = <SongCollection>[];
    final allSongs = <String, SongSummary>{};
    final bySourceLink = <String, List<String>>{};
    void save(String key, List<SongSummary> songs) {
      bySourceLink[key] = [for (final song in songs) song.id];
      for (final song in songs) {
        allSongs.putIfAbsent(song.id, () => song);
      }
    }

    save('latest', latest);
    save('popular', rankings[PopularPeriod.allTime]!);
    for (final entry in rankings.entries) {
      save(entry.key.catalogKey, entry.value);
    }
    final cache = File('.song-cache/parts.json');
    final stored = await cache.exists()
        ? jsonDecode(await cache.readAsString()) as Map<String, dynamic>
        : <String, dynamic>{};
    for (final entry in sources.entries) {
      final slug = entry.key;
      if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(slug)) continue;
      final url = artistUrl(slug);
      try {
        final doc = await _getDoc(client, url);
        final canonical =
            doc.querySelector('link[rel="canonical"]')?.attributes['href'];
        final parts = Uri.tryParse(canonical ?? '')?.pathSegments;
        final key =
            parts != null && parts.length >= 2 && parts.first == 'akkordi'
                ? parts[1]
                : slug;
        final songs = AmdmParser.artistSongs(doc, key, entry.value);
        stdout.writeln('$slug: ${songs.length} songs');
        if (songs.isEmpty) continue;
        save(url, songs);
        final photo = await _artistPhoto(client, doc, slug);
        if (photo != null) photos[slug] = photo;
        if (thematic.any((a) => slugOf(a) == slug) ||
            themes.containsKey(slug)) {
          collections.add(
              SongCollection(title: entry.value, link: url, imageUrl: photo));
        }
        if (ranked.any((a) => slugOf(a) == slug)) {
          artists
              .add(Artist(name: entry.value, songsLink: url, imageUrl: photo));
        }
      } catch (e) {
        stderr.writeln('failed: $e');
      }
    }
    for (final song in [
      ...latest,
      ...rankings.values.expand((songs) => songs)
    ]) {
      final slug = Uri.parse(song.link).pathSegments[1];
      if (photos.containsKey(slug) ||
          song.imageUrl == null ||
          !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(slug)) continue;
      final photo = await _savePhoto(
          client, song.imageUrl!.replaceFirst('/33x33/', '/250/'), slug);
      if (photo != null) photos[slug] = photo;
    }
    collections.sort((a, b) {
      int rank(SongCollection item) {
        final i = thematic.indexWhere((t) => t.songsLink == item.link);
        return i < 0 ? thematic.length : i;
      }

      return rank(a).compareTo(rank(b));
    });
    // Не заменять рабочий каталог пустой выдачей при изменении вёрстки.
    if (artists.length < ranked.length * 0.7 ||
        collections.length < thematic.length * 0.7 ||
        allSongs.length < 1000) {
      throw StateError(
          'Incomplete catalog: ${artists.length} artists, ${collections.length} collections, ${allSongs.length} songs');
    }

    // Сохраняем только обозначения аккордов, без строк текста.
    final featured = <String>{
      for (final songs in rankings.values)
        ...songs.take(18).map((song) => song.id),
      ...bySourceLink['latest']!,
      for (final item in collections) ...bySourceLink[item.link]!.take(2),
    };
    final titles = <String>[
      'лесник',
      'прыгну со скалы',
      'дурак и молния',
      'танец злобного гения',
      'воспоминания о былой любви',
      'камнем по голове',
      'ели мясо мужики',
      'хочу перемен',
      'мое сердце',
      'моё сердце',
      'полковнику никто не пишет',
      'вечная любовь',
      'любовь как случайная смерть',
      'звезда рок-н-ролла',
      'потерянный рай',
      'я свободен',
      'осколок льда',
      'трасса е-95',
      'романс',
      'фантом',
      'туман',
      'лирика',
      'демобилизация',
      '30 лет',
      'без бою',
      'знаешь ли ты',
      'дай мне руку',
      'кофе мой друг',
      'плакала береза',
      'батареи',
      'вечно молодой',
      'зеленоглазое такси',
      'беспечный ангел',
      'зачем топтать мою любовь',
      'прости меня моя любовь',
      'хочешь',
      'исчезли солнечные дни',
      'let it be',
      'hey jude',
      'come as you are',
      'yesterday',
      'hotel california',
      'photograph',
      'perfect',
      'кукла колдуна',
      'выхода нет',
      'батарейка',
      'вечно молодой',
      'земля в иллюминаторе',
      'что такое осень',
      'проклятый старый дом',
      'районы-кварталы',
      'пачка сигарет',
      'группа крови',
      'звезда по имени солнце',
      'беспечный ангел',
      'когда твоя девушка больна',
      'smells like teen spirit',
      'yesterday',
      'creep',
      'wonderwall',
      'nothing else matters',
      'shape of you',
      'зелёные глаза',
      'танцы',
      'орбит без сахара'
    ].toSet();
    for (final song in allSongs.values) {
      if (titles.remove(song.title.toLowerCase())) featured.add(song.id);
    }
    final anchors = <String, Map<String, String>>{};
    final progressions = <String, List<String>>{};
    // Дозагружаем недостающие схемы постепенно, повторно используем результат.
    final now = DateTime.now().toUtc();
    stored.removeWhere((id, value) => !allSongs.containsKey(id));
    for (final item in stored.entries) {
      if (item.value['rows'] != null) {
        progressions[item.key] = (item.value['rows'] as List).cast<String>();
        anchors[item.key] = (item.value['keys'] as Map).cast<String, String>();
      }
    }
    bool fresh(String id) =>
        stored[id] != null &&
        now.difference(DateTime.parse(stored[id]['time'])).inDays <
            (progressions.containsKey(id) ? 30 : 7);
    // Сначала новые песни разных исполнителей, затем старые записи.
    final candidates = allSongs.keys
        .where((id) => !featured.contains(id) && !fresh(id))
        .toList()
      ..shuffle();
    final seenArtists = <String>{};
    final unseen = candidates.where((id) => !stored.containsKey(id)).toList();
    final extra = <String>{
      ...unseen.where((id) => seenArtists.add(allSongs[id]!.artist)),
      ...unseen,
      ...candidates,
    }.take(80);
    for (final id in [...featured, ...extra]) {
      if (fresh(id)) continue;
      final song = allSongs[id]!;
      final uri = Uri.parse(song.link);
      if (uri.scheme != 'https' ||
          uri.host != 'amdm.ru' ||
          !uri.path.startsWith('/akkordi/')) {
        continue;
      }
      try {
        final doc = await _getDoc(client, song.link);
        final chords = AmdmParser.chordRows(doc);
        if (chords.isNotEmpty) {
          progressions[id] = chords;
          anchors[id] = AmdmParser.chordAnchors(doc);
          stored[id] = {
            'time': now.toIso8601String(),
            'rows': chords,
            'keys': anchors[id]
          };
          if (id.contains('/kukla_kolduna/') ||
              id.contains('/prygnu_so_skaly/') ||
              id.contains('/lesnik/'))
            stdout.writeln('MATCH $id: ${anchors[id]!.length}');
        }
        if (chords.isEmpty && stored[id] == null)
          stored[id] = {'time': now.toIso8601String()};
      } catch (e) {
        stderr.writeln('No chords for $id: $e');
      }
    }
    stdout
        .writeln('Progressions: ${progressions.length} of ${allSongs.length}');
    stdout.writeln('IMAGES ${artists.where((a) => a.imageUrl != null).length}');
    if (progressions.isEmpty) throw StateError('No progressions');
    await cache.create(recursive: true);
    await cache.writeAsString(jsonEncode(stored));
    final data = {
      'photos': photos,
      'anchors': anchors,
      'progressions': progressions,
      'fetchedAt': DateTime.now().toUtc().toIso8601String(),
      'artists': artists
          .map((a) => {
                'name': a.name,
                'songsLink': a.songsLink,
                'imageUrl': a.imageUrl,
              })
          .toList(),
      'collections': collections
          .map((c) => {
                'title': c.title,
                'link': c.link,
                'imageUrl': c.imageUrl,
              })
          .toList(),
      'songs': allSongs.values.map((s) => s.toJson()).toList(),
      'bySourceLink': bySourceLink,
    };

    final file = File('web/data/catalog.json');
    await file.create(recursive: true);
    await file.writeAsString(jsonEncode(data));
    final sizeKb = (await file.length()) ~/ 1024;

    stdout.writeln(
      'Wrote ${file.path} ($sizeKb KB): ${artists.length} artists, '
      '${collections.length} collections, ${allSongs.length} songs',
    );
  } finally {
    client.close();
  }
}

Future<Document> _getDoc(http.Client client, String url) async {
  final response =
      await client.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
  if (response.statusCode != 200) {
    throw Exception('HTTP ${response.statusCode} for $url');
  }
  return html_parser
      .parse(utf8.decode(response.bodyBytes, allowMalformed: true));
}

Future<String?> _artistPhoto(
    http.Client client, Document doc, String slug) async {
  try {
    final path = doc
            .querySelector('meta[property="og:image"]')
            ?.attributes['content'] ??
        doc.querySelector('img[src*="/cs/images/artist/"]')?.attributes['src'];
    if (path == null) return null;
    return await _savePhoto(client, path, slug);
  } catch (_) {
    return null;
  }
}

Future<String?> _savePhoto(http.Client client, String path, String slug) async {
  try {
    final uri = Uri.parse(AmdmParser.baseUrl).resolve(path);
    if (uri.host != 'amdm.ru' ||
        uri.scheme != 'https' ||
        !uri.path.startsWith('/cs/images/artist/')) return null;
    final response = await client.get(uri).timeout(const Duration(seconds: 6));
    final bytes = response.bodyBytes;
    if (response.statusCode != 200 ||
        bytes.length < 3 ||
        bytes.length > 1500000 ||
        bytes[0] != 255 ||
        bytes[1] != 216 ||
        bytes[2] != 255) return null;
    final local = 'data/artists/$slug.jpg';
    final file = File('web/$local');
    await file.create(recursive: true);
    await file.writeAsBytes(bytes);
    return local;
  } catch (e) {
    stderr.writeln('No photo for $slug: $e');
    return null;
  }
}
