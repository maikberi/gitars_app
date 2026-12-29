import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/song.dart';

class ProfileStore extends ChangeNotifier {
  static const _historyKey = 'song_history_v1';
  static const _speedKey = 'song_scroll_speed_v1';
  static const _hapticsKey = 'tuner_haptics_v1';
  static const scrollSpeeds = [8, 18, 35, 65, 105];

  final _history = <SongSummary>[];
  Future<SharedPreferences?>? _prefs;
  bool _disposed = false;
  int _scrollSpeed = 1;
  bool _tunerHaptics = true;

  List<SongSummary> get history => List.unmodifiable(_history);
  int get scrollSpeed => _scrollSpeed;
  bool get tunerHaptics => _tunerHaptics;

  Future<SharedPreferences?> load() => _prefs ??= _load();

  Future<SharedPreferences?> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed) return null;
      final seen = <String>{};
      for (final raw in prefs.getStringList(_historyKey) ?? const <String>[]) {
        try {
          final song =
              SongSummary.fromJson(jsonDecode(raw) as Map<String, dynamic>);
          if (seen.add(song.id)) _history.add(song);
          if (_history.length == 100) break;
        } on Exception {
          // Skip an unreadable entry without losing the rest of the history.
        } on TypeError {
          continue;
        }
      }
      _scrollSpeed =
          (prefs.getInt(_speedKey) ?? 1).clamp(0, scrollSpeeds.length - 1);
      _tunerHaptics = prefs.getBool(_hapticsKey) ?? true;
      notifyListeners();
      return prefs;
    } on Exception {
      return null;
    }
  }

  Future<void> recordSong(SongSummary song) async {
    final prefs = await load();
    if (_disposed) return;
    _history.removeWhere((item) => item.id == song.id);
    _history.insert(0, song);
    if (_history.length > 100) _history.removeLast();
    notifyListeners();
    await _persist(prefs?.setStringList(
      _historyKey,
      _history.map((item) => jsonEncode(item.toJson())).toList(),
    ));
  }

  Future<void> clearHistory() async {
    final prefs = await load();
    if (_disposed) return;
    _history.clear();
    notifyListeners();
    await _persist(prefs?.remove(_historyKey));
  }

  Future<void> setScrollSpeed(int value) async {
    final prefs = await load();
    if (_disposed) return;
    _scrollSpeed = value.clamp(0, scrollSpeeds.length - 1);
    notifyListeners();
    await _persist(prefs?.setInt(_speedKey, _scrollSpeed));
  }

  Future<void> setTunerHaptics(bool value) async {
    final prefs = await load();
    if (_disposed) return;
    _tunerHaptics = value;
    notifyListeners();
    await _persist(prefs?.setBool(_hapticsKey, value));
  }

  Future<void> _persist(Future<bool>? write) async {
    try {
      await write;
    } on Exception {
      // The profile remains usable if local storage is unavailable.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
