import 'dart:convert';
import 'dart:io';

/// Explicitly supplied content only. No external requests or scraping.
class LicensedCatalog {
  LicensedCatalog._(this._songs);
  final Map<String, Map<String, Object?>> _songs;
  static final _validId = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$');

  static Future<LicensedCatalog?> fromEnvironment() async {
    final file = Platform.environment['LICENSED_CATALOG_FILE']?.trim() ?? '';
    final raw = Platform.environment['LICENSED_CATALOG_JSON'] ?? '';
    if (file.isNotEmpty && raw.isNotEmpty) {
      throw const FormatException('Configure only one licensed catalog input');
    }
    if (file.isEmpty && raw.isEmpty) return null;
    return LicensedCatalog.fromJson(
        file.isNotEmpty ? await File(file).readAsString() : raw);
  }

  factory LicensedCatalog.fromJson(String raw) {
    final data = jsonDecode(raw);
    if (data is! Map || data['songs'] is! List) {
      throw const FormatException('Expected a songs array');
    }
    final songs = <String, Map<String, Object?>>{};
    for (final row in data['songs'] as List) {
      if (row is! Map ||
          row['id'] is! String ||
          !_validId.hasMatch(row['id'] as String) ||
          row['title'] is! String || (row['title'] as String).trim().isEmpty ||
          row['artist'] is! String || (row['artist'] as String).trim().isEmpty ||
          !const {'owned', 'licensed', 'public_domain'}.contains(row['rights']) ||
          row['lines'] is! List) {
        throw const FormatException('Invalid record or rights declaration');
      }
      final id = row['id'] as String;
      if (songs.containsKey(id)) throw const FormatException('Duplicate song id');
      final lines = <Map<String, Object>>[];
      for (final line in row['lines'] as List) {
        if (line is! Map || line['text'] is! String || line['chord'] is! bool) {
          throw const FormatException('Invalid song line');
        }
        lines.add({'text': line['text'] as String, 'chord': line['chord'] as bool});
      }
      if (!lines.any((row) => row['chord'] == false && (row['text'] as String).trim().isNotEmpty) ||
          !lines.any((row) => row['chord'] == true && (row['text'] as String).trim().isNotEmpty)) {
        throw const FormatException('Song must include text and chords');
      }
      final groups = row['collections'] ?? [];
      if (groups is! List || groups.any((g) => g is! String || g.trim().isEmpty)) {
        throw const FormatException('Invalid collections');
      }
      songs[id] = {
        'id': id,
        'title': (row['title'] as String).trim(),
        'artist': (row['artist'] as String).trim(),
        'link': 'licensed:/song/$id',
        'lines': lines,
        'collections': groups.cast<String>().toSet().toList(),
        'featured': row['featured'] == true,
      };
    }
    return LicensedCatalog._(songs);
  }

  Map<String, Object?> _index() {
    final artistGroups = <String, List<String>>{};
    final themes = <String, List<String>>{};
    final summaries = <Map<String, Object?>>[];
    final featured = <String>[];
    for (final song in _songs.values) {
      final id = song['id'] as String;
      final artist = song['artist'] as String;
      artistGroups.putIfAbsent(artist, () => []).add(id);
      for (final group in song['collections'] as List<String>) {
        themes.putIfAbsent(group, () => []).add(id);
      }
      if (song['featured'] == true) featured.add(id);
      summaries.add({for (final key in ['id', 'title', 'artist', 'link']) key: song[key]});
    }
    String link(String kind, String label) =>
        'licensed:/$kind/${Uri.encodeComponent(label)}';
    return {
      'artists': [
        for (final name in artistGroups.keys)
          {'name': name, 'songsLink': link('artist', name)},
      ],
      'collections': [
        for (final name in themes.keys)
          {'title': name, 'link': link('collection', name)},
      ],
      'songs': summaries,
      'bySourceLink': {
        for (final e in artistGroups.entries) link('artist', e.key): e.value,
        for (final e in themes.entries) link('collection', e.key): e.value,
        'popular': featured,
        'popular/allTime': featured,
        'latest': _songs.keys.toList().reversed.toList(),
      },
    };
  }

  void handle(HttpRequest request) {
    final response = request.response;
    final path = request.uri.path;
    if (path == '/licensed/health') {
      response.write(jsonEncode({'ok': true, 'songs': _songs.length}));
    } else if (path == '/licensed/catalog') {
      response.write(jsonEncode(_index()));
    } else if (path == '/licensed/song') {
      final id = request.uri.queryParameters['id'];
      if (id == null || !_validId.hasMatch(id)) {
        response.statusCode = HttpStatus.badRequest;
        response.write('{"error":"invalid_id"}');
        return;
      }
      final song = _songs[id];
      if (song == null) {
        response.statusCode = HttpStatus.notFound;
        response.write('{"error":"not_found"}');
        return;
      }
      response.write(jsonEncode({'id': song['id'], 'lines': song['lines']}));
    } else {
      response.statusCode = HttpStatus.notFound;
    }
  }
}
