import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/song.dart';

/// Локальный кэш последних открытых песен. Ошибка хранилища не блокирует чтение.
class SongCache {
  static const _key = 'recent_song_details_v1';
  static const _pinned = 'favorite_song_details_v1';
  static const _ttl = Duration(days: 7);
  Future<void> _writes = Future.value();

  Future<SongDetails?> read(SongSummary song, {bool pinned = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('${pinned ? _pinned : _key}:${song.id}');
      if (raw == null) return null;
      final data = jsonDecode(raw) as Map;
      if (!pinned &&
          DateTime.now().difference(DateTime.parse(data['time'])) > _ttl)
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

  String _encode(SongDetails song) => jsonEncode({
        'time': DateTime.now().toUtc().toIso8601String(),
        'lyrics': song.fromLyricsService,
        'lines': [
          for (final l in song.lines) [l.text, l.isChordLine]
        ]
      });

  Future<void> pin(SongDetails song, {required bool Function() isFavorite}) {
    return _writes = _writes.then((_) async {
      try {
        if (!song.lines
            .any((line) => !line.isChordLine && line.text.trim().isNotEmpty))
          return;
        final current = await read(song.summary, pinned: true);
        if (current != null && _quality(current) > _quality(song)) return;
        final prefs = await SharedPreferences.getInstance();
        if (isFavorite())
          await prefs.setString('$_pinned:${song.summary.id}', _encode(song));
      } catch (_) {
        // Storage may be unavailable.
      }
    });
  }

  int _quality(SongDetails song) => song.chordsUsed.isEmpty
      ? 1
      : song.fromLyricsService
          ? 2
          : 3;

  Future<void> unpin(SongSummary song) {
    return _writes = _writes.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('$_pinned:${song.id}');
      } catch (_) {
        // Storage may be unavailable.
      }
    });
  }

  Future<void> write(SongDetails song) {
    return _writes = _writes.then((_) async {
      try {
        final data = _encode(song);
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
