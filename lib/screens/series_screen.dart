import 'package:flutter/material.dart';

import '../app.dart';
import '../l10n/l10n.dart';
import '../models.dart';
import '../widgets/favorite_button.dart';
import '../widgets/app_image.dart';
import '../widgets/comments_section.dart';
import '../widgets/state_views.dart';
import 'watch_screen.dart';

class SeriesScreen extends StatefulWidget {
  const SeriesScreen({super.key, required this.series});

  final Series series;

  @override
  State<SeriesScreen> createState() => _SeriesScreenState();
}

class _SeriesScreenState extends State<SeriesScreen> {
  Future<List<Episode>>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= AppScope.apiOf(context).fetchSeriesEpisodes(widget.series.id);
  }

  Future<void> _reload() async {
    final api = AppScope.apiOf(context);
    final future = api.fetchSeriesEpisodes(widget.series.id);
    setState(() => _future = future);
    try {
      await future;
    } catch (_) {}
  }

  void _watch(List<Episode> episodes, int index) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => WatchScreen(episode: episodes[index], playlist: episodes),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final series = widget.series;
    return Scaffold(
      body: FutureBuilder<List<Episode>>(
        future: _future,
        builder: (context, snapshot) {
          final episodes = snapshot.data ?? <Episode>[];
          return CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                actions: <Widget>[
                  FavoriteButton(seriesId: series.id, color: Colors.white),
                  const SizedBox(width: 4),
                ],
                expandedHeight: 300,
                backgroundColor: scheme.surface,
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      AppImage(url: series.imageUrl),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[
                              Colors.black.withValues(alpha: 0.35),
                              Colors.black.withValues(alpha: 0.1),
                              scheme.surface,
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 14,
                        child: Text(
                          series.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          if (series.hasRating)
                            _Stat(
                              icon: Icons.star_rounded,
                              color: const Color(0xFFFFD700),
                              label: '${l10n.get('series_rating')} ${series.ratingLabel}',
                            ),
                          _Stat(
                            icon: Icons.visibility_outlined,
                            color: scheme.onSurface.withValues(alpha: 0.6),
                            label: '${L10n.views(series.views)} ${l10n.get('series_views')}',
                          ),
                          _Stat(
                            icon: Icons.playlist_play_rounded,
                            color: scheme.onSurface.withValues(alpha: 0.6),
                            label: '${episodes.isNotEmpty ? episodes.length : series.episodeTotal} '
                                '${l10n.get('series_episode')}',
                          ),
                          if (series.category.trim().isNotEmpty)
                            _Stat(
                              icon: Icons.sell_outlined,
                              color: scheme.onSurface.withValues(alpha: 0.6),
                              label: series.category,
                            ),
                        ],
                      ),
                      if (series.description.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(
                          l10n.get('series_about'),
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          series.description,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurface.withValues(alpha: 0.75),
                                height: 1.45,
                              ),
                        ),
                      ],
                      if (episodes.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () => _watch(episodes, 0),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(l10n.get('series_play_first')),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Text(
                            l10n.get('series_episodes'),
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${episodes.length}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurface.withValues(alpha: 0.5),
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),
              if (snapshot.connectionState == ConnectionState.waiting)
                const SliverToBoxAdapter(child: LoadingView(height: 160))
              else if (snapshot.hasError)
                SliverToBoxAdapter(
                  child: ErrorView(message: '${snapshot.error}', onRetry: _reload),
                )
              else if (episodes.isEmpty)
                SliverToBoxAdapter(
                  child: EmptyView(message: l10n.get('series_no_episodes')),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 118,
                      childAspectRatio: 1.05,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final episode = episodes[index];
                        return _EpisodeButton(
                          episode: episode,
                          onTap: () => _watch(episodes, index),
                        );
                      },
                      childCount: episodes.length,
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: CommentsSection(seriesId: widget.series.id),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.color, required this.label});

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _EpisodeButton extends StatelessWidget {
  const _EpisodeButton({required this.episode, required this.onTap});

  final Episode episode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AppImage(url: episode.thumbnail),
            DecoratedBox(
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45)),
            ),
            Center(
              child: Text(
                '${episode.episodeNumber}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Positioned(
              bottom: 4,
              left: 6,
              right: 6,
              child: Text(
                L10n.views(episode.views),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 10,
                ),
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: Icon(Icons.play_circle_fill_rounded,
                  size: 16, color: scheme.secondary),
            ),
          ],
        ),
      ),
    );
  }
}
