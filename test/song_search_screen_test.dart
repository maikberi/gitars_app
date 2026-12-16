import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitars_app/data/models/song.dart';
import 'package:gitars_app/data/repositories/songs_repository.dart';
import 'package:gitars_app/data/services/favorites_store.dart';
import 'package:gitars_app/features/songs/songs_screen.dart';
import 'package:provider/provider.dart';

class _DelayedCatalog extends SongsRepository {
  final initial = Completer<List<SongSummary>>();
  @override
  Future<List<SongSummary>> fetchSongsPage(
      {required int page, String? query}) async {
    if (query == null) return initial.future;
    return [
      SongSummary.fromLink(
          artist: 'Сплин',
          title: query,
          link: 'https://amdm.ru/akkordi/splin/23932/vyhoda_net/')
    ];
  }
}

void main() {
  testWidgets('Typing while the first page loads keeps the newest results',
      (tester) async {
    final repo = _DelayedCatalog();
    addTearDown(repo.dispose);
    await tester.pumpWidget(ChangeNotifierProvider(
        create: (_) => FavoritesStore(),
        child:
            MaterialApp(home: Scaffold(body: SongsScreen(repository: repo)))));
    await tester.enterText(find.byType(TextField), 'Выхода нет');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(find.text('Сплин'), findsOneWidget);
    repo.initial.complete(
        [SongSummary.fromLink(artist: 'ДДТ', title: 'Осень', link: 'other')]);
    await tester.pumpAndSettle();
    expect(find.text('ДДТ'), findsNothing);
    expect(find.text('Сплин'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('ДДТ'), findsOneWidget);
  });
}
