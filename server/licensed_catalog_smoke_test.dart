import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'licensed_catalog.dart';
import 'song_api.dart';

void check(bool value, String message) {
  if (!value) throw StateError(message);
}

Future<void> main() async {
  final raw = jsonEncode({
    'songs': [
      {
        'id': 'test-record-1',
        'title': 'Synthetic exercise',
        'artist': 'Test author',
        'rights': 'owned',
        'collections': ['Exercises'],
        'featured': true,
        'lines': [
          {'text': 'C', 'chord': true},
          {'text': 'This is an original test sentence.', 'chord': false},
        ],
      },
    ],
  });
  final catalog = LicensedCatalog.fromJson(raw);
  try {
    LicensedCatalog.fromJson(raw.replaceFirst('"owned"', '"unknown"'));
    throw StateError('Undeclared rights were accepted');
  } on FormatException {
    // expected
  }

  var externalCalls = 0;
  final blockedClient = MockClient((_) async {
    externalCalls++;
    throw StateError('Unexpected external request');
  });
  final api = SongApi(blockedClient,
      allowedOrigin: 'https://example.invalid', licensedCatalog: catalog);
  final httpServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  httpServer.listen(api.handle);
  final base = Uri.http('127.0.0.1:${httpServer.port}', '/licensed/');
  final client = http.Client();
  try {
    final index = await client.get(base.resolve('catalog'),
        headers: {'origin': 'https://example.invalid'});
    check(index.statusCode == 200, 'Catalog not returned');
    check(index.headers['access-control-allow-origin'] == 'https://example.invalid',
        'CORS for web origin missing');
    final data = jsonDecode(index.body) as Map;
    final songs = data['songs'] as List;
    check(songs.length == 1, 'Catalog count mismatch');
    check(songs.first['id'] == 'test-record-1', 'ID mismatch');
    check(!songs.first.containsKey('lines'), 'Index contains song body');
    final native = await client.get(base.resolve('song?id=test-record-1'));
    check(native.statusCode == 200, 'Native detail unavailable');
    final details = jsonDecode(native.body) as Map;
    check(details['id'] == 'test-record-1' && (details['lines'] as List).length == 2,
        'Incorrect detail');
    final missing = await client.get(base.resolve('song?id=missing'));
    check(missing.statusCode == 404, 'Missing record should be 404');
    final unsafe = await client.get(base.resolve('song?id=https%3A%2F%2Fexample.invalid'));
    check(unsafe.statusCode == 400, 'URL must not be a valid song ID');
    final wrongOrigin = await client.get(base.resolve('catalog'),
        headers: {'origin': 'https://not-allowed.invalid'});
    check(wrongOrigin.statusCode == 403, 'Unexpected origin accepted');
    check(externalCalls == 0, 'Licensed catalog used an external service');
    stdout.writeln('Licensed HTTP catalog: all loopback checks passed');
  } finally {
    client.close();
    blockedClient.close();
    await httpServer.close(force: true);
  }
}
