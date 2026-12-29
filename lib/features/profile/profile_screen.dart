import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/song_tile.dart';
import '../../data/repositories/songs_repository.dart';
import '../../data/services/favorites_store.dart';
import '../../data/services/profile_store.dart';
import '../song_detail/song_detail_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.repository,
    required this.onFavoritesTap,
  });

  final SongsRepository repository;
  final VoidCallback onFavoritesTap;

  void _open(BuildContext context, String title, Widget body) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(appBar: AppBar(title: Text(title)), body: body),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<FavoritesStore>().count;
    final history = context.watch<ProfileStore>().history.length;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        children: [
          Text('Профиль', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 20),
          _ProfileTile(
            icon: Icons.favorite_border_rounded,
            title: 'Избранное',
            count: favorites,
            onTap: onFavoritesTap,
          ),
          _ProfileTile(
            icon: Icons.history_rounded,
            title: 'История просмотров',
            count: history,
            onTap: () => _open(context, 'История просмотров',
                _HistoryScreen(repository: repository)),
          ),
          _ProfileTile(
            icon: Icons.settings_outlined,
            title: 'Настройки',
            onTap: () => _open(context, 'Настройки', const _SettingsScreen()),
          ),
          _ProfileTile(
            icon: Icons.help_outline_rounded,
            title: 'Помощь и поддержка',
            onTap: () =>
                _open(context, 'Помощь и поддержка', const _SupportScreen()),
          ),
        ],
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile(
      {required this.icon,
      required this.title,
      required this.onTap,
      this.count});

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: AppColors.divider),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            onTap: onTap,
            minTileHeight: 70,
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.primaryMuted,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: AppColors.primary),
            ),
            title: Text(title,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (count != null)
                  Text('$count',
                      style: const TextStyle(color: AppColors.textSecondary)),
                const Icon(Icons.chevron_right_rounded,
                    color: AppColors.textSecondary),
              ],
            ),
          ),
        ),
      );
}

class _HistoryScreen extends StatelessWidget {
  const _HistoryScreen({required this.repository});

  final SongsRepository repository;

  Future<void> _confirmClear(BuildContext context, ProfileStore profile) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Очистить историю просмотров?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Отмена')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Очистить')),
        ],
      ),
    );
    if (confirmed == true) await profile.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileStore>();
    final history = profile.history;
    if (history.isEmpty) {
      return const Center(child: Text('Здесь появятся открытые песни'));
    }
    return SafeArea(
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        itemCount: history.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _confirmClear(context, profile),
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Очистить историю'),
              ),
            );
          }
          final song = history[index - 1];
          return SongTile(
            song: song,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) =>
                  SongDetailScreen(song: song, repository: repository),
            )),
          );
        },
      ),
    );
  }
}

class _SettingsScreen extends StatelessWidget {
  const _SettingsScreen();

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileStore>();
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              title: const Text('Начальная скорость прокрутки'),
              trailing: DropdownButton<int>(
                value: profile.scrollSpeed,
                items: [
                  for (var index = 0;
                      index < ProfileStore.scrollSpeeds.length;
                      index++)
                    DropdownMenuItem(value: index, child: Text('${index + 1}')),
                ],
                onChanged: (value) {
                  if (value != null) profile.setScrollSpeed(value);
                },
              ),
            ),
          ),
          Card(
            child: SwitchListTile(
              title: const Text('Вибрация тюнера'),
              subtitle: const Text('При точной настройке струны'),
              value: profile.tunerHaptics,
              onChanged: profile.setTunerHaptics,
            ),
          ),
        ],
      ),
    );
  }
}

class _SupportScreen extends StatelessWidget {
  const _SupportScreen();

  static const _email = 'berlevm@yandex.ru';

  Future<void> _writeEmail(BuildContext context) async {
    try {
      if (await launchUrl(Uri(scheme: 'mailto', path: _email))) return;
    } on Exception {
      // A device may have no mail client.
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Не удалось открыть почту. Скопируйте адрес.')),
    );
  }

  Future<void> _copyEmail(BuildContext context) async {
    await Clipboard.setData(const ClipboardData(text: _email));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Адрес скопирован')),
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Почта поддержки',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    const SelectableText(_email,
                        style: TextStyle(color: AppColors.primary)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => _writeEmail(context),
                          icon: const Icon(Icons.mail_outline_rounded),
                          label: const Text('Написать'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _copyEmail(context),
                          icon: const Icon(Icons.copy_rounded),
                          label: const Text('Копировать'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.privacy_tip_outlined),
              title: const Text('Политика конфиденциальности'),
              trailing: const Icon(Icons.open_in_new_rounded),
              onTap: () => launchUrl(
                Uri.parse('https://maikberi.github.io/gitars_app/privacy.html'),
                mode: LaunchMode.externalApplication,
              ),
            ),
          ],
        ),
      );
}
