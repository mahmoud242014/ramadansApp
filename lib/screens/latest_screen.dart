import 'package:flutter/material.dart';

import '../app.dart';
import '../models.dart';
import '../widgets/episode_tile.dart';
import '../widgets/state_views.dart';
import 'watch_screen.dart';

class LatestScreen extends StatefulWidget {
  const LatestScreen({super.key});

  @override
  State<LatestScreen> createState() => _LatestScreenState();
}

class _LatestScreenState extends State<LatestScreen> {
  Future<HomeData>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= AppScope.apiOf(context).fetchHome();
  }

  Future<void> _reload() async {
    final api = AppScope.apiOf(context);
    final future = api.fetchHome();
    setState(() => _future = future);
    try {
      await future;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.get('latest_title'))),
      body: FutureBuilder<HomeData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView(height: 420);
          }
          if (snapshot.hasError) {
            return Center(
              child: SingleChildScrollView(
                child: ErrorView(message: '${snapshot.error}', onRetry: _reload),
              ),
            );
          }
          final episodes = snapshot.data?.latestEpisodes ?? <Episode>[];
          if (episodes.isEmpty) {
            return Center(child: EmptyView(message: l10n.get('latest_empty')));
          }
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: episodes.length,
              separatorBuilder: (context, index) => const Divider(height: 1, indent: 16, endIndent: 16),
              itemBuilder: (context, index) {
                final episode = episodes[index];
                return EpisodeTile(
                  episode: episode,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => WatchScreen(episode: episode, playlist: episodes),
                  )),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
