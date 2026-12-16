import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/song.dart';

/// Локальный кэш последних открытых песен. Ошибка хранилища не блокирует чтение.
class SongCache {
  static const _key = 'recent_song_details_v1';
  static const _ttl = Duration(days: 7);
  Future<void> _writes = Future.value();

  Future<SongDetails?> read(SongSummary song) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_key:${song.id}');
      if (raw == null) return null;
      final data = jsonDecode(raw) as Map;
      if (DateTime.now().difference(DateTime.parse(data['time'])) > _ttl)
        return null;
      final lines = [
        for (final l in data['lines']) SongLine(text: l[0], isChordLine: l[1])
      ];
      if (lines.isEmpty) return null;
      return SongDetails(
          summary: song, lines: lines, fromLyricsService: data['lyrics']);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(SongDetails song) {
    return _writes = _writes.then((_) async {
      try {
        final data = jsonEncode({
          'time': DateTime.now().toUtc().toIso8601String(),
          'lyrics': song.fromLyricsService,
          'lines': [
            for (final l in song.lines) [l.text, l.isChordLine]
          ]
        });
        if (data.length > 30000) return;
        final prefs = await SharedPreferences.getInstance();
        final ids = prefs.getStringList(_key)?.toList() ?? <String>[];
        final id = song.summary.id;
        ids.remove(id);
        ids.add(id);
        while (ids.length > 30) {
          await prefs.remove('$_key:${ids.removeAt(0)}');
        }
        await prefs.setStringList(_key, ids);
        await prefs.setString('$_key:$id', data);
      } catch (_) {/* Режим инкогнито или хранилище заполнено. */}
    });
  }
}
