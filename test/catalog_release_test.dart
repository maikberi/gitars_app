import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gitars_app/data/repositories/songs_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('Catalog keeps distinct arrangements and tolerates incomplete records',
      () async {
    Map<String, String> song(String id) => {
          'id': id,
          'link': 'https://example.test/songs/band/$id/',
          'title': 'Песня',
          'artist': 'Группа',
        };
    final client = MockClient((request) async {
      expect(request.url.path, endsWith('/data/catalog.json'));
      return http.Response.bytes(
          utf8.encode(jsonEncode({
            'songs': [
              song('first'),
              null,
              {'title': 'invalid'},
              song('second'),
              song('first')
            ],
            'bySourceLink': {
              'https://example.test/group': ['second', 'first']
            },
          })),
          200);
    });
    final repository = SongsRepository(httpClient: client);
    addTearDown(repository.dispose);

    final results =
        await repository.fetchSongsPage(page: 1, query: 'Группа Песня');
    expect(results.map((song) => song.id), ['first', 'second']);
    final section =
        await repository.fetchSongsFromLink('https://example.test/group');
    expect(section.map((song) => song.id), ['second', 'first']);
  });
}
