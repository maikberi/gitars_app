import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gitars_app/data/models/song.dart';
import 'package:gitars_app/data/repositories/songs_repository.dart';
import 'package:gitars_app/data/services/chords_api_service.dart';
import 'package:gitars_app/data/services/licensed_song_api_client.dart';
import 'package:gitars_app/data/services/song_cache.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const item = SongSummary(
  id: 'demo-1', title: 'Synthetic example', artist: 'Test',
  link: 'https://example.invalid/demo-1',
);
const preview = SongDetails(summary: item, lines: [
  SongLine(text: 'C', isChordLine: true),
]);
const complete = SongDetails(summary: item, lines: [
  SongLine(text: 'C', isChordLine: true),
  SongLine(text: 'This is an original test sentence.', isChordLine: false),
]);

http.Response demoResponse({String id = 'demo-1'}) => http.Response(
    jsonEncode({
      'id': id,
      'lines': [
        {'text': 'C', 'chord': true},
        {'text': 'This is an original test sentence.', 'chord': false},
      ],
    }), 200, headers: {'content-type': 'application/json; charset=utf-8'});

class NoLegacyCalls extends ChordsApiService {
  int calls = 0;
  NoLegacyCalls() : super(client: MockClient((_) async {
    throw StateError('Unexpected external request');
  }));
  @override
  Future<SongDetails> fetchSongDetails(SongSummary song) async {
    calls++;
    throw StateError('Legacy source must not be called in authorized mode');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('chord preview is lower quality than full content', () {
    expect(preview.hasText, isFalse);
    expect(const SongDetails(summary: item, lines: [
      SongLine(text: 'Verse:', isChordLine: false),
      SongLine(text: 'C', isChordLine: true),
    ]).hasText, isFalse);
    expect(preview.contentQuality, lessThan(complete.contentQuality));
    expect(complete.hasText, isTrue);
  });

  test('authorized catalog receives an opaque id and returns content', () async {
    final client = MockClient((r) async {
      expect(r.url.host, 'catalog.example.invalid');
      expect(r.url.queryParameters['id'], 'demo-1');
      return demoResponse();
    });
    final api = LicensedSongApiClient(client,
      Uri.parse('https://catalog.example.invalid/song'));
    final song = await api.fetch(item);
    expect(song.hasText, isTrue);
    expect(song.chordsUsed, ['C']);
    client.close();
  });

  test('configured catalog bypasses legacy providers; refreshes partial cache', () async {
    await SongCache().write(preview);
    final legacy = NoLegacyCalls();
    final client = MockClient((_) async => demoResponse());
    final repository = SongsRepository(api: legacy, httpClient: client,
      licensedSongEndpoint: Uri.parse('https://catalog.example.invalid/song'));
    final updates = await repository.watchSong(item).toList();
    expect(updates.map((s) => s.hasText).toList(), [false, true]);
    expect(legacy.calls, 0);
    repository.dispose();
  });

  test('wrong record identifier is rejected', () async {
    final client = MockClient((_) async => demoResponse(id: 'wrong'));
    final api = LicensedSongApiClient(client,
      Uri.parse('https://catalog.example.invalid/song'));
    await expectLater(api.fetch(item), throwsA(isA<LicensedSongApiException>()));
    client.close();
  });

  test('HTTP error remains visible through repository', () async {
    final legacy = NoLegacyCalls();
    final client = MockClient((_) async => http.Response('', 503));
    final repository = SongsRepository(api: legacy, httpClient: client,
      licensedSongEndpoint: Uri.parse('https://catalog.example.invalid/song'));
    await expectLater(repository.watchSong(item),
      emitsError(isA<LicensedSongApiException>().having(
          (e) => e.message, 'message', contains('503'))));
    expect(legacy.calls, 0);
    repository.dispose();
  });

  test('licensed catalog uses a common index, local search, no legacy calls', () async {
    final legacy = NoLegacyCalls();
    final client = MockClient((r) async {
      expect(r.url.path, '/licensed/catalog');
      return http.Response(jsonEncode({
        'artists': [{'name': 'Test', 'songsLink': 'licensed:/artist/Test'}],
        'collections': [{'title': 'Exercises', 'link': 'licensed:/collection/Exercises'}],
        'songs': [{'id': 'demo-1', 'title': 'Synthetic example',
          'artist': 'Test', 'link': 'licensed:/song/demo-1'}],
        'bySourceLink': {'licensed:/collection/Exercises': ['demo-1'], 'popular': ['demo-1']},
      }), 200);
    });
    final repository = SongsRepository(api: legacy, httpClient: client,
      licensedSongEndpoint: Uri.parse('https://catalog.example.invalid/licensed/song'));
    final home = await repository.fetchHomeSnapshot();
    expect(home.songs.single.id, 'demo-1');
    expect(home.collections.single.title, 'Exercises');
    expect((await repository.fetchSongsPage(page: 1, query: 'Synthetic')).single.id, 'demo-1');
    expect(await repository.fetchSongsPage(page: 1, query: 'unknown'), isEmpty);
    expect((await repository.fetchSongsFromLink('licensed:/collection/Exercises')).single.id, 'demo-1');
    expect(await repository.fetchSongsFromLink('licensed:/collection/missing'), isEmpty);
    expect(legacy.calls, 0);
    repository.dispose();
  });

  test('unsafe endpoint fails without making a request', () async {
    final client = MockClient((_) async => throw StateError('Network used'));
    final api = LicensedSongApiClient(client,
      Uri.parse('http://catalog.example.invalid/song'));
    await expectLater(api.fetch(item), throwsA(isA<LicensedSongApiException>()));
    client.close();
  });
}
