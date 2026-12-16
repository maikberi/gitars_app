import 'package:flutter_test/flutter_test.dart';
import 'package:gitars_app/data/models/song.dart';
import 'package:gitars_app/data/models/song_search.dart';
import 'package:gitars_app/data/services/amdm_parser.dart';
import 'package:html/parser.dart';

void main() {
  test('Artist pages: relative URLs, duplicate links, unrelated artists', () {
    final songs = AmdmParser.artistSongs(parse('''
      <a href="/akkordi/splin/23932/vyhoda_net/">Выхода нет</a>
      <a href="https://amdm.ru/akkordi/splin/23932/vyhoda_net/#section">дубль</a>
      <a href="/akkordi/other/234/title/">не тот исполнитель</a>'''), 'splin',
        'Сплин');
    expect(
        songs.single.link, 'https://amdm.ru/akkordi/splin/23932/vyhoda_net/');
    expect(
        searchSongs(songs, 'нет   СПЛИН — выхода').single.title, 'Выхода нет');
  });
  test('Search matches ё, е and returns exact title first', () {
    final list = [
      for (final s in ['Ёлка в лесу', 'Ёлка'])
        SongSummary.fromLink(title: s, artist: 'Тест', link: s)
    ];
    expect(searchSongs(list, 'елка').first.title, 'Ёлка');
    expect(searchSongs(list, '').length, 2);
  });
  test('Backup rows contain chords only', () {
    expect(
        AmdmParser.chordRows(parse(
            '<pre class="podbor__text">Am D7 G\nТекст песни\nEm C</pre>')),
        ['Am  D7  G', 'Em  C']);
  });
}
