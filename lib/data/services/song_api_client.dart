import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/song.dart';

class SongApiClient {
  SongApiClient(this.client, this.endpoint);

  final http.Client client;
  final Uri endpoint;

  Future<SongDetails?> fetch(SongSummary song) async {
    final link = Uri.tryParse(song.link);
    if (link == null || link.scheme != 'https' || link.host != 'amdm.ru') {
      return null;
    }
    final uri = endpoint.replace(queryParameters: {'path': link.path});
    final response = await client.get(uri).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return null;
    final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map;
    final lines = [
      for (final row in data['lines'] as List)
        SongLine(
            text: row['text'] as String, isChordLine: row['chord'] as bool),
    ];
    if (!lines.any((line) => line.isChordLine) ||
        !lines
            .any((line) => !line.isChordLine && line.text.trim().isNotEmpty)) {
      return null;
    }
    return SongDetails(summary: song, lines: lines);
  }
}
