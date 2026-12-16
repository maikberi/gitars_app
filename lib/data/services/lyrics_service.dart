import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/song.dart';

String normalizeLyrics(String text) => text
    .toLowerCase()
    .replaceAll('ё', 'е')
    .replaceAll(RegExp(r'[^a-zа-я0-9]'), '');

/// Одинаковый результат для Dart VM (сборка) и JavaScript (браузер).
String lineKey(String text) {
  final normalized = normalizeLyrics(text);
  if (normalized.length < 5) return '';
  var hash = 5381;
  for (final c in normalized.codeUnits) {
    hash = (hash * 33 + c) & 0x7fffffff;
  }
  return '${normalized.length}-${hash.toRadixString(36)}';
}

class LyricsService {
  final http.Client client;
  LyricsService(this.client);

  Future<List<SongLine>?> find(
      SongSummary song, Map<String, String> chords) async {
    final uri = Uri.https('lrclib.net', '/api/search',
        {'artist_name': song.artist, 'track_name': song.title});
    final response = await client.get(uri).timeout(const Duration(seconds: 7));
    if (response.statusCode != 200) return null;
    final records = jsonDecode(utf8.decode(response.bodyBytes)) as List;
    final artist = normalizeLyrics(song.artist);
    final title = normalizeLyrics(song.title);
    if (artist.isEmpty || title.isEmpty) return null;
    List<SongLine>? best;
    var bestScore = -1;
    for (final r in records.whereType<Map>()) {
      if (normalizeLyrics(r['artistName'] ?? '') != artist) continue;
      final String track = r['trackName'] ?? '';
      final exact = normalizeLyrics(track) == title;
      final stripped = track.replaceFirst(RegExp(r'\s*\([^()]+\)\s*$'), '');
      if (!exact && normalizeLyrics(stripped) != title) continue;
      final String lyrics = (r['plainLyrics'] ?? '').toString().trim();
      if (lyrics.isEmpty) continue;
      final result = <SongLine>[];
      var matches = 0;
      final lines = const LineSplitter().convert(lyrics);
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        var row = chords[lineKey(line)];
        // Источники могут по-разному переносить одну строку куплета.
        // Не пересекаем границы строф и не подставляем аккорды по позиции.
        if (row == null && chords.isNotEmpty && line.trim().isNotEmpty) {
          var combined = line;
          for (var j = i + 1; j < lines.length && j <= i + 2; j++) {
            if (lines[j].trim().isEmpty) break;
            combined += lines[j];
            row = chords[lineKey(combined)];
            if (row != null) break;
          }
        }
        if (row != null) {
          result.add(SongLine(text: row, isChordLine: true));
          matches++;
        }
        result.add(SongLine(text: line, isChordLine: false));
      }
      final score = matches * 2 + (exact ? 1 : 0);
      if (score > bestScore) {
        bestScore = score;
        best = result;
      }
    }
    return best;
  }
}
