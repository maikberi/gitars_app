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

    expect(find.text('Гитара'), findsNothing);
    expect(find.byTooltip('Обновить каталог'), findsNothing);
    expect(find.text('Песня, исполнитель или аккорд'), findsOneWidget);
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    final navigation = find.byType(NavigationBar);
    expect(tester.widget<NavigationBar>(navigation).destinations, hasLength(5));
    expect(find.text('Метроном'), findsNothing);
    await tester.tap(find.descendant(
      of: navigation,
      matching: find.text('Аккорды'),
    ));
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(navigation).selectedIndex, 3);
  });

  testWidgets('Artist carousel starts at Korol i Shut and wraps both ways',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _ArtistCarouselRepository();
    addTearDown(repository.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HomeScreen(repository: repository, selectTab: (_) {}),
      ),
    ));
    await tester.pumpAndSettle();

    final carousel = find.byType(PageView);
    final view = tester.widget<PageView>(carousel);
    final controller = view.controller!;
    expect(tester.getCenter(find.text('Король и Шут')).dx, closeTo(195, 1));
    expect(controller.viewportFraction, .92);
    final start = controller.initialPage.toDouble();
    await tester.drag(carousel, const Offset(280, 0));
    await tester.pumpAndSettle();
    expect(controller.page, closeTo(start - 1, .01));
    expect(tester.getCenter(find.text('Последний исполнитель')).dx,
        closeTo(195, 1));
    await tester.drag(carousel, const Offset(-280, 0));
    await tester.pumpAndSettle();
    expect(controller.page, closeTo(start, .01));
    expect(tester.getCenter(find.text('Король и Шут')).dx, closeTo(195, 1));
  });

  testWidgets('Home shows eight square themes in a stationary two-column grid',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 1050));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _ThemeRepository();
    addTearDown(repository.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HomeScreen(repository: repository, selectTab: (_) {}),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(PageView), findsNothing);
    final grid = tester.widget<GridView>(find.byType(GridView).last);
    expect(grid.physics, isA<NeverScrollableScrollPhysics>());
    expect(grid.childrenDelegate.estimatedChildCount, 8);
    final first = find.widgetWithText(InkWell, 'Тема 1');
    final second = find.widgetWithText(InkWell, 'Тема 2');
    final third = find.widgetWithText(InkWell, 'Тема 3');
    final firstSize = tester.getSize(first);
    expect(firstSize.width, closeTo(firstSize.height, .01));
    expect(tester.getTopLeft(second).dy, tester.getTopLeft(first).dy);
    expect(
        tester.getTopLeft(third).dy, greaterThan(tester.getTopLeft(first).dy));
    expect(find.text('Тема 8'), findsOneWidget);
    expect(find.text('Тема 9'), findsNothing);

    await tester.tap(find.widgetWithText(TextButton, 'Все'));
    await tester.pumpAndSettle();
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.text('Тема 9'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Тема 9'), findsNothing);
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

class _ArtistCarouselRepository extends SongsRepository {
  @override
  Future<HomeSnapshot> fetchHomeSnapshot({bool refresh = false}) async =>
      const HomeSnapshot(
        artists: [
          Artist(
              name: 'Другой исполнитель',
              songsLink: 'https://amdm.ru/akkordi/artist/'),
          Artist(
              name: 'Король и Шут',
              songsLink: 'https://amdm.ru/akkordi/korol_i_shut/'),
          Artist(
              name: 'Последний исполнитель',
              songsLink: 'https://amdm.ru/akkordi/last/'),
        ],
        songs: [],
        collections: [],
      );
}
