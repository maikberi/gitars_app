import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/songs_repository.dart';
import 'data/services/profile_store.dart';
import 'features/chords/chords_screen.dart';
import 'features/home/home_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/songs/songs_screen.dart';
import 'features/tuner/tuner_screen.dart';

class GitarsApp extends StatelessWidget {
  const GitarsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ProfileStore()..load(),
      lazy: false,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Гитара',
        theme: AppTheme.dark,
        home: const RootShell(),
      ),
    );
  }
}

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  final _repository = SongsRepository();
  int _index = 0;

  late final List<Widget> _pages = [
    HomeScreen(
      repository: _repository,
      selectTab: (i) => setState(() => _index = i),
    ),
    SongsScreen(repository: _repository),
    const SizedBox.shrink(),
    const ChordsScreen(),
    ProfileScreen(repository: _repository, onFavoritesTap: _openFavorites),
  ];

  void _openFavorites() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Избранное')),
        body: SongsScreen(repository: _repository, favoritesOnly: true),
      ),
    ));
  }

  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home_rounded),
      label: 'Главная',
    ),
    NavigationDestination(
      icon: Icon(Icons.library_music_outlined),
      selectedIcon: Icon(Icons.library_music_rounded),
      label: 'Песни',
    ),
    NavigationDestination(
      icon: Icon(Icons.mic_none_rounded),
      selectedIcon: Icon(Icons.mic_rounded),
      label: 'Тюнер',
    ),
    NavigationDestination(
      icon: Icon(Icons.grid_view_outlined),
      selectedIcon: Icon(Icons.grid_view_rounded),
      label: 'Аккорды',
    ),
    NavigationDestination(
      icon: Icon(Icons.person_outline_rounded),
      selectedIcon: Icon(Icons.person_rounded),
      label: 'Профиль',
    ),
  ];

  @override
  void dispose() {
    _repository.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      extendBody: true,
      body: IndexedStack(
        index: _index,
        children: [
          for (var i = 0; i < _pages.length; i++)
            if (i == 2 && _index == 2) const TunerScreen() else _pages[i],
        ],
      ),
      bottomNavigationBar: _GlassNavigation(
        child: _index == 2
            ? SafeArea(
                top: false,
                child: Row(
                  children: [
                    for (var i = 0; i < _destinations.length; i++)
                      Expanded(
                        child: Semantics(
                          selected: i == _index,
                          button: true,
                          child: InkWell(
                            onTap: () => setState(() => _index = i),
                            child: Container(
                              height: 54,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    i == _index ? AppColors.primaryMuted : null,
                                borderRadius: BorderRadius.circular(32),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  IconTheme(
                                    data: IconThemeData(
                                      size: 23,
                                      color: i == _index
                                          ? AppColors.primary
                                          : AppColors.textSecondary,
                                    ),
                                    child: _destinations[i].icon,
                                  ),
                                  Text(
                                    _destinations[i].label,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: i == _index
                                          ? AppColors.primary
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              )
            : NavigationBarTheme(
                data: NavigationBarThemeData(
                  iconTheme: WidgetStateProperty.resolveWith(
                    (states) => IconThemeData(
                      size: 23,
                      color: states.contains(WidgetState.selected)
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                  ),
                  labelTextStyle: WidgetStateProperty.resolveWith((states) {
                    final selected = states.contains(WidgetState.selected);
                    return TextStyle(
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    );
                  }),
                ),
                child: NavigationBar(
                  height: 64,
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  indicatorColor: AppColors.primaryMuted,
                  selectedIndex: _index,
                  onDestinationSelected: (index) =>
                      setState(() => _index = index),
                  destinations: _destinations,
                ),
              ),
      ),
    );
  }
}

class _GlassNavigation extends StatelessWidget {
  const _GlassNavigation({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned.fill(
        child: IgnorePointer(
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.background.withValues(alpha: 0),
                      AppColors.background.withValues(alpha: .77),
                      AppColors.background.withValues(alpha: .91),
                    ],
                    stops: const [0, .42, 1],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      child,
    ]);
  }
}
