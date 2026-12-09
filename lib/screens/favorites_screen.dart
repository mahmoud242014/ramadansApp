import 'package:flutter/material.dart';

import '../app.dart';
import '../data/api_client.dart';
import '../models.dart';
import '../widgets/favorite_button.dart';
import '../widgets/app_image.dart';
import 'series_screen.dart';
import 'auth/auth_flow_screen.dart';

/// The visitor's saved series. The site keeps favourites at series level only.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  Future<FavoritesPage>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= _load();
  }

  Future<FavoritesPage> _load() {
    final token = AppScope.of(context).auth.session.value?.token;
    if (token == null) return Future<FavoritesPage>.value(const FavoritesPage(items: [], total: 0));
    return AppScope.of(context).api.fetchFavorites(token: token);
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final auth = AppScope.of(context).auth;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.get('favorites_title'))),
      body: auth.session.value?.token == null
          ? _SignInPrompt(onSignedIn: _reload)
          : FutureBuilder<FavoritesPage>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  final error = snapshot.error;
                  return _Message(
                    icon: Icons.cloud_off_rounded,
                    text: error is ApiException ? error.message : 'Could not load your list.',
                    action: TextButton(onPressed: _reload, child: Text(l10n.get('retry'))),
                  );
                }
                final page = snapshot.data ?? const FavoritesPage(items: [], total: 0);
                if (page.items.isEmpty) {
                  return _Message(
                    icon: Icons.favorite_border_rounded,
                    text: l10n.get('favorites_empty'),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => _reload(),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: page.items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) => _FavoriteTile(
                      item: page.items[index],
                      onRemoved: _reload,
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _FavoriteTile extends StatelessWidget {
  const _FavoriteTile({required this.item, required this.onRemoved});

  final FavoriteItem item;
  final VoidCallback onRemoved;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final subtitle = [
      if (item.year.isNotEmpty) item.year,
      if (item.category.isNotEmpty) item.category,
      '${item.episodesCount} episodes',
    ].join(' - ');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => SeriesScreen(series: item.toSeries())),
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 72,
                height: 104,
                child: AppImage(
                  url: item.poster,
                  width: 72,
                  height: 104,
                  radius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(subtitle, style: TextStyle(color: scheme.onSurface.withValues(alpha: 0.7))),
                    if (item.lastEpisodeNumber != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Latest: episode ${item.lastEpisodeNumber}',
                        style: TextStyle(color: scheme.onSurface.withValues(alpha: 0.7)),
                      ),
                    ],
                    if (item.rating > 0) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.star_rounded, size: 16, color: scheme.secondary),
                          Text(item.rating.toStringAsFixed(1)),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              FavoriteButton(seriesId: item.seriesId),
            ],
          ),
        ),
      ),
    );
  }
}

class _SignInPrompt extends StatelessWidget {
  const _SignInPrompt({required this.onSignedIn});

  final VoidCallback onSignedIn;

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    return _Message(
      icon: Icons.lock_outline_rounded,
      text: l10n.get('favorites_sign_in'),
      action: FilledButton(
        onPressed: () async {
          final ok = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => const AuthFlowScreen()),
          );
          if (ok == true) onSignedIn();
        },
        child: Text(l10n.get('settings_sign_in')),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 48, color: scheme.onSurface.withValues(alpha: 0.4)),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
