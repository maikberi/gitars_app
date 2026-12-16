import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gitars_app/data/models/song.dart';
import 'package:gitars_app/data/repositories/songs_repository.dart';
import 'package:gitars_app/data/services/song_cache.dart';

void main() {
  const song = SongSummary(id: 'a', artist: 'Artist', title: 'Song', link: 'a');
  const words = SongLine(text: 'Verse', isChordLine: false);
  const row = SongLine(text: 'Am D', isChordLine: true);
  const plain =
      SongDetails(summary: song, lines: [words], fromLyricsService: true);
  const full = SongDetails(summary: song, lines: [row, words]);
  test('Early lyrics are upgraded as soon as chords arrive', () async {
    final lateSource = Completer<SongDetails>();
    final stream = StreamIterator(
        SongsRepository.bestSong([lateSource.future, Future.value(plain)]));
    expect(await stream.moveNext(), true);
    expect(stream.current, plain);
    lateSource.complete(full);
    expect(await stream.moveNext(), true);
    expect(stream.current, full);
    expect(await stream.moveNext(), false);
  });
  test('Chord rows alone cannot replace lyrics', () async {
    expect(
        await SongsRepository.bestSong([
          Future.error(Exception()),
          Future.value(const SongDetails(summary: song, lines: [row])),
          Future.value(plain)
        ]).toList(),
        [plain]);
  });
  test('Reopening from storage preserves chords and lyrics', () async {
    SharedPreferences.setMockInitialValues({});
    await SongCache().write(full);
    final saved = await SongCache().read(song);
    expect(saved!.chordsUsed, ['Am', 'D']);
    expect(saved.lines.last.text, 'Verse');
  });
}
