import 'song.dart';

final _separators = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
String _normalize(String value) => value
    .toLowerCase()
    .replaceAll('ё', 'е')
    .replaceAll(_separators, ' ')
    .trim();

List<SongSummary> searchSongs(List<SongSummary> songs, String? query) {
  final q = _normalize(query ?? '');
  if (q.isEmpty) return songs;
  final words = q.split(' ');
  final exact = <SongSummary>[],
      prefix = <SongSummary>[],
      rest = <SongSummary>[];
  for (final song in songs) {
    final title = _normalize(song.title);
    final artist = _normalize(song.artist);
    final full = '$artist $title';
    final compact = full.replaceAll(' ', '');
    if (title == q || artist == q) {
      exact.add(song);
    } else if (title.startsWith(q) || full.startsWith(q)) {
      prefix.add(song);
    } else if (words.every(full.contains) ||
        compact.contains(q.replaceAll(' ', ''))) {
      rest.add(song);
    }
  }
  return [...exact, ...prefix, ...rest];
}
