import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gitars_app/data/models/song.dart';
import 'package:gitars_app/data/services/amdm_parser.dart';
import 'package:gitars_app/data/services/lyrics_service.dart';
import 'package:html/parser.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final song = SongSummary.fromLink(
      title: 'Тест', artist: 'Тестовый артист', link: 'track');
  test('Use only matching artist and title, attach chords to matching lines',
      () async {
    final map = AmdmParser.chordAnchors(parse(
        '<pre class="podbor__text">Am C\nВесёлый тест!\nDm\nВторая строчка</pre>'));
    final service = LyricsService(MockClient((request) async {
      expect(request.url.queryParameters['artist_name'], song.artist);
      return http.Response.bytes(
          utf8.encode(jsonEncode([
            {
              'artistName': 'Другой',
              'trackName': song.title,
              'plainLyrics': 'Ошибка'
            },
            {
              'artistName': song.artist,
              'trackName': 'Тест 2',
              'plainLyrics': 'Ошибка'
            },
            {
              'artistName': song.artist,
              'trackName': 'Тест (из сериала)',
              'plainLyrics': 'Вступление\nвеселый тест\nВторая строчка'
            },
          ])),
          200);
    }));
    final lines = await service.find(song, map);
    expect(lines!.map((l) => l.text),
        ['Вступление', 'Am  C', 'веселый тест', 'Dm', 'Вторая строчка']);
    expect(lines[1].isChordLine, isTrue);
  });
  test('A chord line can span two lyric lines but never two verses', () async {
    final service = LyricsService(MockClient((_) async => http.Response.bytes(
        utf8.encode(jsonEncode([
          {
            'artistName': song.artist,
            'trackName': song.title,
            'plainLyrics': 'Первая\nстрока\nВторая\n\nстрока'
          },
        ])),
        200)));
    final lines = await service.find(
        song, {lineKey('Первая строка'): 'Em', lineKey('Вторая строка'): 'Am'});
    expect(lines!.where((l) => l.isChordLine).map((l) => l.text), ['Em']);
    expect(lines.first.text, 'Em');
  });
  test('Conflicting chords on repeated lines are not guessed', () {
    expect(
        AmdmParser.chordAnchors(
            parse('<pre class="podbor__text">C\nПовтор\nG\nПовтор</pre>')),
        isEmpty);
  });
  test('An empty result is not a successful song', () async {
    final service =
        LyricsService(MockClient((_) async => http.Response('[]', 200)));
    expect(await service.find(song, {}), isNull);
  });
}
