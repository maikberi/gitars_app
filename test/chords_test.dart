import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitars_app/data/models/chord.dart';
import 'package:gitars_app/data/models/song.dart';
import 'package:gitars_app/data/repositories/songs_repository.dart';
import 'package:gitars_app/data/services/chords_api_service.dart';
import 'package:gitars_app/features/chords/chords_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('All 96 shapes sound the required notes in standard tuning', () {
    const intervals = {
      '': [0, 4, 7],
      'm': [0, 3, 7],
      '7': [0, 4, 7, 10],
      'm7': [0, 3, 7, 10],
      'maj7': [0, 4, 7, 11],
      'sus2': [0, 2, 7],
      'sus4': [0, 5, 7],
      '5': [0, 7],
    };
    expect(ChordShape.names.toSet(), hasLength(96));
    for (final name in ChordShape.names) {
      final shape = ChordShape.lookup(name)!;
      final root = RegExp(r'^[A-G]#?').stringMatch(name)!;
      final notes = <int>{};
      for (var i = 0; i < 6; i++) {
        final fret = shape.frets[i];
        expect(shape.fingers[i] != 0, fret > 0, reason: name);
        if (fret < 0) continue;
        if (fret > 0) {
          expect(fret - shape.firstFret, inInclusiveRange(0, 3), reason: name);
        }
        notes.add(
            ([4, 9, 2, 7, 11, 4][i] + fret - ChordShape.roots.indexOf(root)) %
                12);
      }
      // В открытом C7 (x32310) традиционно опускают квинту.
      expect(
          notes,
          name == 'C7'
              ? {0, 4, 10}
              : intervals[name.substring(root.length)]!.toSet(),
          reason: name);
    }
    expect(ChordShape.lookup('B♭m')!.frets, ChordShape.lookup('A#m')!.frets);
  });

  testWidgets('Mobile chord grid and enlarged diagram', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: ChordsScreen())));
    await tester.tap(find.text('A').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('баррэ'), findsOneWidget);
  });

  test('Skip empty proxy response, retry after failure and reuse success',
      () async {
    var requests = 0;
    final api = ChordsApiService(
        useProxies: true,
        client: MockClient((req) async {
          requests++;
          if (requests == 6) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            return http.Response('<pre class="podbor__text">Am D</pre>', 200);
          }
          return http.Response('<pre class="podbor__text"> </pre>', 200);
        }));
    final repo = SongsRepository(api: api);
    final song = SongSummary.fromLink(
        title: 'Test', artist: 'Test', link: 'https://amdm.ru/akkordi/test/');
    await expectLater(
        repo.fetchSongDetails(song), throwsA(isA<ChordsApiException>()));
    expect((await repo.fetchSongDetails(song)).lines.first.text, 'Am D');
    await repo.fetchSongDetails(song);
    expect(requests, 8);
  });
}
