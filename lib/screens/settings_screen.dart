import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../config.dart';
import '../data/auth.dart';
import 'favorites_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'auth/auth_flow_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final settings = AppScope.settingsOf(context);
    final auth = AppScope.of(context).auth;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.get('settings_title'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          _Header(title: l10n.get('settings_account')),
          ValueListenableBuilder<AuthSession?>(
            valueListenable: auth.session,
            builder: (context, session, _) {
              if (session == null) {
                return ListTile(
                  leading: const Icon(Icons.person_outline_rounded),
                  title: Text(l10n.get('settings_sign_in')),
                  subtitle: Text(
                    auth.isAvailable
                        ? l10n.get('settings_sign_in_hint')
                        : l10n.get('settings_sign_in_soon'),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => const AuthFlowScreen()),
                  ),
                );
              }
              return Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.person_rounded),
                    title: Text(session.displayName ?? session.phone),
                    subtitle: Text(session.phone),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ProfileScreen()),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.favorite_border_rounded),
                    title: Text(l10n.get('settings_my_list')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const FavoritesScreen()),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.notifications_none_rounded),
                    title: Text(l10n.get('settings_notifications')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                    ),
                  ),
                ],
              );
            },
          ),
          _Header(title: l10n.get('settings_language')),
          _ChoiceTile(
            label: l10n.get('settings_arabic'),
            selected: settings.locale == 'ar',
            onTap: () => settings.setLocale('ar'),
          ),
          _ChoiceTile(
            label: l10n.get('settings_english'),
            selected: settings.locale == 'en',
            onTap: () => settings.setLocale('en'),
          ),
          _Header(title: l10n.get('settings_theme')),
          _ChoiceTile(
            label: l10n.get('settings_theme_dark'),
            selected: settings.themeMode == ThemeMode.dark,
            onTap: () => settings.setThemeMode(ThemeMode.dark),
          ),
          _ChoiceTile(
            label: l10n.get('settings_theme_light'),
            selected: settings.themeMode == ThemeMode.light,
            onTap: () => settings.setThemeMode(ThemeMode.light),
          ),
          _ChoiceTile(
            label: l10n.get('settings_theme_system'),
            selected: settings.themeMode == ThemeMode.system,
            onTap: () => settings.setThemeMode(ThemeMode.system),
          ),
          _Header(title: l10n.get('settings_about')),
          ListTile(
            leading: const Icon(Icons.public_rounded),
            title: Text(l10n.get('settings_visit_site')),
            subtitle: Text(AppConfig.siteUrl),
            trailing: const Icon(Icons.copy_rounded, size: 18),
            onTap: () async {
              await Clipboard.setData(const ClipboardData(text: AppConfig.siteUrl));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(l10n.get('settings_copied'))),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.code_rounded),
            title: Text(l10n.get('settings_source')),
            subtitle: const Text('github.com/mahmoud242014/ramadansApp'),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline_rounded),
            title: Text(l10n.get('settings_version')),
            subtitle: Text(AppConfig.appVersion),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
            child: Text(
              AppConfig.siteName,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.4),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: scheme.secondary,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      title: Text(label),
      trailing: selected
          ? Icon(Icons.check_circle_rounded, size: 20, color: scheme.secondary)
          : Icon(Icons.circle_outlined,
              size: 20, color: scheme.onSurface.withValues(alpha: 0.25)),
      onTap: onTap,
    );
  }
}
