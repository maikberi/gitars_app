import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:gitars_app/data/models/song.dart';
import 'package:gitars_app/data/services/song_api_client.dart';
import '../server/song_api.dart';

void main() {
  test('Song API preserves line order and shares one cached AmDm response',
      () async {
    var calls = 0;
    final upstream = MockClient((request) async {
      calls++;
      expect(request.url.toString(), 'https://amdm.ru/akkordi/test/42/song/');
      expect((request).followRedirects, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return http.Response(
        '<div class="podbor__text">Соседний блок</div>'
        '<pre class="podbor__text">Am D\nСтрока песни\nC G\nСледующая строка</pre>',
        200,
        headers: {'content-type': 'text/html; charset=utf-8'},
      );
    });
    final api = SongApi(upstream, allowedOrigin: 'https://maikberi.github.io');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(api.handle);
    addTearDown(() => server.close(force: true));
    addTearDown(upstream.close);
    final httpClient = http.Client();
    addTearDown(httpClient.close);
    final endpoint = Uri.parse('http://127.0.0.1:${server.port}/song');
    final client = SongApiClient(httpClient, endpoint);
    final song = SongSummary.fromLink(
      title: 'Песня',
      artist: 'Группа',
      link: 'https://amdm.ru/akkordi/test/42/song/',
    );

    final results = await Future.wait([client.fetch(song), client.fetch(song)]);
    expect(results.first!.lines.map((line) => line.text),
        ['Am D', 'Строка песни', 'C G', 'Следующая строка']);
    expect(results.first!.chordsUsed, ['Am', 'D', 'C', 'G']);
    expect(results.last!.summary.id, song.id);
    expect(await client.fetch(song), isNotNull);
    expect(calls, 1);
    final rejected = await httpClient.get(
      endpoint.replace(queryParameters: {'path': 'https://other.example/song'}),
    );
    expect(rejected.statusCode, 400);
    final forbidden = await httpClient.get(
      endpoint.replace(queryParameters: {'path': Uri.parse(song.link).path}),
      headers: {'origin': 'https://other.example'},
    );
    expect(forbidden.statusCode, 403);
    expect(calls, 1);
  });
}
