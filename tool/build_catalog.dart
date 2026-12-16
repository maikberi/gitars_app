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
    stdout.writeln('Fetching homepage…');
    final homeDoc = await _getDoc(client, AmdmParser.baseUrl);
    final sources = {
      ...artistNames,
      for (final artist in AmdmParser.parsePopularArtists(homeDoc))
        if (Uri.parse(artist.songsLink).pathSegments.length >= 2)
          Uri.parse(artist.songsLink).pathSegments[1]: artist.name,
      for (final slug in themes.keys) slug: themes[slug]!.$1,
    };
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

    final popularDoc =
        await _getDoc(client, '${AmdmParser.baseUrl}/akkordi/popular/');
    save('popular', AmdmParser.parseSongRows(popularDoc));
    for (final entry in sources.entries) {
      if (artists.any((a) => a.name == entry.value)) continue;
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
        if (themes.containsKey(slug)) {
          collections
              .add(themeCollections.firstWhere((item) => item.link == url));
        } else {
          final photo = await _artistPhoto(client, doc, slug);
          artists
              .add(Artist(name: entry.value, songsLink: url, imageUrl: photo));
        }
      } catch (e) {
        stderr.writeln('failed: $e');
      }
    }
    // Не заменять рабочий каталог пустой выдачей при изменении вёрстки.
    if (artists.isEmpty || collections.isEmpty || allSongs.length < 100) {
      throw StateError(
          'Incomplete catalog: ${artists.length} artists, ${collections.length} collections, ${allSongs.length} songs');
    }

    // Сохраняем только обозначения аккордов, без строк текста.
    final featured = <String>{
      ...bySourceLink['popular']!.take(24),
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
    for (final id in featured) {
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
          if (id.contains('/kukla_kolduna/') ||
              id.contains('/prygnu_so_skaly/') ||
              id.contains('/lesnik/'))
            stdout.writeln('MATCH $id: ${anchors[id]!.length}');
        }
      } catch (e) {
        stderr.writeln('No chords for $id: $e');
      }
    }
    stdout.writeln(
        'Check progressions: ${progressions.length} of ${featured.length}');
    stdout.writeln('IMAGES ${artists.where((a) => a.imageUrl != null).length}');
    final data = {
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
                'imageUrl': null,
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
