import 'package:flutter/material.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/songs_repository.dart';
import 'features/chords/chords_screen.dart';
import 'features/home/home_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/songs/songs_screen.dart';
import 'features/tuner/tuner_screen.dart';

class GitarsApp extends StatelessWidget {
  const GitarsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Гитара',
      theme: AppTheme.dark,
      home: const RootShell(),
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
        repository: _repository, selectTab: (i) => setState(() => _index = i)),
    SongsScreen(repository: _repository),
    const TunerScreen(),
    const ChordsScreen(),
    const ProfileScreen(),
  ];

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
      icon: Icon(Icons.speed_outlined),
      selectedIcon: Icon(Icons.speed_rounded),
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
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xff212824), Color(0xff151816)],
          ),
          border: Border(top: BorderSide(color: Color(0xff343d37))),
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            iconTheme:
                WidgetStateProperty.resolveWith((states) => IconThemeData(
                      size: 23,
                      color: states.contains(WidgetState.selected)
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    )),
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color:
                    selected ? AppColors.textPrimary : AppColors.textSecondary,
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
            onDestinationSelected: (index) => setState(() => _index = index),
            destinations: _destinations,
          ),
        ),
      ),
    );
  }
}
