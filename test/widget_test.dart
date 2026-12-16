import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:gitars_app/app.dart';
import 'package:gitars_app/data/models/artist.dart';
import 'package:gitars_app/data/repositories/songs_repository.dart';
import 'package:gitars_app/features/home/home_screen.dart';
import 'package:gitars_app/data/services/favorites_store.dart';

void main() {
  testWidgets('Home screen renders with bottom navigation', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<FavoritesStore>(
        create: (_) => FavoritesStore(),
        child: const GitarsApp(),
      ),
    );
    await tester.pump();

    expect(find.text('Гитара'), findsOneWidget);
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
  });

  testWidgets('Home theme carousel opens the full list and preserves its page',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _ThemeRepository();
    addTearDown(repository.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HomeScreen(repository: repository, selectTab: (_) {}),
      ),
    ));
    await tester.pumpAndSettle();

    final carousel = find.byType(PageView);
    final first =
        find.byKey(const ValueKey('https://amdm.ru/akkordi/theme_1/'));
    final second =
        find.byKey(const ValueKey('https://amdm.ru/akkordi/theme_2/'));
    final third =
        find.byKey(const ValueKey('https://amdm.ru/akkordi/theme_3/'));
    final firstSize = tester.getSize(first);
    expect(firstSize.width, closeTo(firstSize.height, .01));
    expect(tester.getTopLeft(second).dy, tester.getTopLeft(first).dy);
    expect(
        tester.getTopLeft(third).dy, greaterThan(tester.getTopLeft(first).dy));
    final controller = tester.widget<PageView>(carousel).controller!;
    expect(controller.viewportFraction, lessThan(.85));
    expect(controller.page, 0);
    await tester.drag(carousel, const Offset(-290, 0));
    await tester.pumpAndSettle();
    expect(controller.page, 1);
    expect(
        find.byWidgetPredicate((widget) =>
            widget is Semantics &&
            widget.properties.label == 'Тематические подборки, 2 из 2'),
        findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Все'));
    await tester.pumpAndSettle();
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.text('Тема 9'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(controller.page, 1);
  });
}

class _ThemeRepository extends SongsRepository {
  @override
  Future<HomeSnapshot> fetchHomeSnapshot({bool refresh = false}) async =>
      HomeSnapshot(
        artists: [],
        songs: [],
        collections: List.generate(
            9,
            (index) => SongCollection(
                  title: 'Тема ${index + 1}',
                  link: 'https://amdm.ru/akkordi/theme_${index + 1}/',
                )),
      );
}
