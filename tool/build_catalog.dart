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
    for(final path in ['korol_i_shut/23540/kukla_kolduna','splin/23932/vyhoda_net','kino']){
      final r=await client.get(Uri.parse('https://amdm.ru/akkordi/$path/'));
      final doc=html_parser.parse(utf8.decode(r.bodyBytes,allowMalformed:true));
      final lines=AmdmParser.parseSongLines(doc);
      print('Check $path: ${r.statusCode}, frame: ${r.headers["x-frame-options"]} / ${r.headers["content-security-policy"]}, lines: ${lines?.length}, chords: ${doc.querySelectorAll(".podbor__chord").length}, links: ${doc.querySelectorAll("a[href]").map((a)=>a.attributes["href"]).where((s)=>s!=null && s.contains("/akkordi/") && RegExp(r"/[0-9]+/").hasMatch(s)).take(3)}');
    }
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
      if(artists.any((a)=>a.name==entry.value)) continue;
      final slug = entry.key;
      if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(slug)) continue;
      final url = artistUrl(slug);
      try {
        final doc = await _getDoc(client, url);
        final canonical=doc.querySelector('link[rel="canonical"]')?.attributes['href'];
        final parts=Uri.tryParse(canonical??'')?.pathSegments;
        final key=parts!=null && parts.length>=2 && parts.first=='akkordi' ? parts[1] : slug;
        final songs = AmdmParser.artistSongs(doc, key, entry.value);
        if(songs.length<3) {
          stdout.writeln('Source $slug: $canonical ${doc.querySelector("title")?.text} ${doc.querySelectorAll("a[href]").map((a)=>a.attributes["href"]).where((s)=>s!=null && RegExp(r"/[0-9]+/").hasMatch(s)).take(2)}');
        }
        stdout.writeln('$slug: ${songs.length} songs');
        if (songs.isEmpty) continue;
        save(url, songs);
        if (themes.containsKey(slug)) {
          collections
              .add(themeCollections.firstWhere((item) => item.link == url));
        } else {
          artists.add(Artist(name: entry.value, songsLink: url));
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

    final data = {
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
