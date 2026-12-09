import 'dart:ui';

import 'package:flutter/material.dart';

import '../app.dart';
import '../data/watch_history.dart';
import '../l10n/l10n.dart';
import '../models.dart';
import '../theme/brand.dart';
import '../widgets/app_image.dart';
import '../widgets/comments_section.dart';
import '../widgets/episode_row.dart';
import '../widgets/favorite_button.dart';
import '../widgets/state_views.dart';
import 'watch_screen.dart';

/// One title: its art, what the site knows about it, and its episodes.
///
/// The play button opens the episode this device last had a position in, and
/// the episode list shows that position. The site has no watch history, so
/// nothing here claims to know what was watched elsewhere.
class SeriesScreen extends StatefulWidget {
  const SeriesScreen({super.key, required this.series});

  final Series series;

  @override
  State<SeriesScreen> createState() => _SeriesScreenState();
}

class _SeriesScreenState extends State<SeriesScreen> {
  Future<SeriesDetail>? _future;
  WatchLedger _ledger = WatchLedger.empty;
  bool _expanded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_future == null) {
      _future = AppScope.apiOf(context).fetchSeriesDetail(widget.series.id);
      _loadProgress();
    }
  }

  Future<void> _loadProgress() async {
    final service = AppScope.historyOf(context);
    await service.load();
    if (!mounted) return;
    setState(() => _ledger = service.ledger);
  }

  Future<void> _reload() async {
    final api = AppScope.apiOf(context);
    final future = api.fetchSeriesDetail(widget.series.id);
    setState(() => _future = future);
    await _loadProgress();
    try {
      await future;
    } catch (_) {
      // The FutureBuilder renders the error.
    }
  }

  Future<void> _watch(List<Episode> episodes, Episode episode) async {
    final index = episodes.indexOf(episode);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => WatchScreen(
        episode: episode,
        playlist: index >= 0 ? episodes : <Episode>[episode],
      ),
    ));
    if (mounted) await _loadProgress();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final headerHeight = width >= 900 ? 360.0 : (width * 0.66).clamp(200.0, 320.0);
    return Scaffold(
      body: FutureBuilder<SeriesDetail>(
        future: _future,
        builder: (context, snapshot) {
          final detail = snapshot.data;
          final series = detail?.series ?? widget.series;
          final episodes = detail?.episodes ?? const <Episode>[];
          final target = _ledger.resumeTarget(episodes);
          final targetProgress = target == null ? 0.0 : _ledger.progressOf(target);
          final resuming = targetProgress > 0;
          final synopsis = series.synopsis;
          return CustomScrollView(
            slivers: <Widget>[
              SliverAppBar(
                pinned: true,
                expandedHeight: headerHeight,
                backgroundColor: Brand.surface,
                foregroundColor: Colors.white,
                actions: <Widget>[
                  FavoriteButton(seriesId: series.id, color: Colors.white),
                  const SizedBox(width: 4),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: _SeriesHeader(series: series),
                ),
              ),
              SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 860),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 96,
                                  height: 144,
                                  child: AppImage(url: series.posterUrl),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      series.title,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w900,
                                            height: 1.2,
                                          ),
                                    ),
                                    const SizedBox(height: 8),
                                    _MetaChips(series: series),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: Row(
                            children: <Widget>[
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: target == null ? null : () => _watch(episodes, target),
                                  icon: const Icon(Icons.play_arrow_rounded, size: 26),
                                  label: Text(
                                    resuming ? l10n.get('hero_continue') : l10n.get('hero_play'),
                                  ),
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 50),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              FavoriteButton(
                                seriesId: series.id,
                                color: Colors.white,
                                label: l10n.get('hero_mylist'),
                              ),
                            ],
                            ),
                          ),
                          if (synopsis.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 18),
                            Text(
                              synopsis,
                              maxLines: _expanded ? null : 4,
                              overflow: _expanded ? null : TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.75),
                                    height: 1.5,
                                  ),
                            ),
                            if (synopsis.length > 160)
                              TextButton(
                                onPressed: () => setState(() => _expanded = !_expanded),
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(0, 32),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text(l10n.get('more')),
                              ),
                          ],
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (snapshot.connectionState == ConnectionState.waiting)
                const SliverToBoxAdapter(child: LoadingView(height: 180))
              else if (snapshot.hasError)
                SliverToBoxAdapter(
                  child: ErrorView(message: '${snapshot.error}', onRetry: _reload),
                )
              else if (episodes.isEmpty)
                SliverToBoxAdapter(
                  child: EmptyView(message: l10n.get('series_no_episodes')),
                )
              else ...<Widget>[
                SliverToBoxAdapter(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 860),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                        child: Row(
                          children: <Widget>[
                            Text(
                              l10n.get('series_episodes'),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${episodes.length}',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.45),
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final episode = episodes[index];
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 860),
                          child: EpisodeRow(
                            episode: episode,
                            poster: series.posterUrl,
                            progress: _ledger.progressOf(episode),
                            resuming: resuming && episode.id == target?.id,
                            finished: _ledger.isFinished(episode.id),
                            onTap: () => _watch(episodes, episode),
                          ),
                        ),
                      );
                    },
                    childCount: episodes.length,
                  ),
                ),
              ],
              SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 860),
                    child: CommentsSection(seriesId: series.id),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SeriesHeader extends StatelessWidget {
  const _SeriesHeader({required this.series});

  final Series series;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (series.hasBackdrop)
          AppImage(url: series.backdrop)
        else
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
            child: Transform.scale(scale: 1.2, child: AppImage(url: series.imageUrl)),
          ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0x40050505), Color(0xCC050505), Color(0xFF050505)],
              stops: <double>[0.0, 0.62, 1.0],
            ),
          ),
        ),
      ],
    );
  }
}

/// Only what the payload actually carries: rating, year, category. A field the
/// site leaves empty is omitted, never printed as a dash.
class _MetaChips extends StatelessWidget {
  const _MetaChips({required this.series});

  final Series series;

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final theme = Theme.of(context);
    final chips = <Widget>[];
    if (series.hasRating) {
      chips.add(_Chip(
        icon: Icons.star_rounded,
        color: Brand.gold,
        text: series.ratingLabel,
      ));
    }
    if (series.releaseYear > 0) {
      chips.add(_Chip(text: '${series.releaseYear}'));
    }
    if (series.category.trim().isNotEmpty) {
      chips.add(_Chip(text: series.category));
    }
    if (series.subCategory.trim().isNotEmpty) {
      chips.add(_Chip(text: series.subCategory));
    }
    if (series.episodeTotal > 0) {
      chips.add(_Chip(text: '${series.episodeTotal} ${l10n.get('series_episode')}'));
    }
    if (series.views > 0) {
      chips.add(_Chip(
        icon: Icons.visibility_outlined,
        color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
        text: '${L10n.views(series.views)} ${l10n.get('series_views')}',
      ));
    }
    if (chips.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 8, runSpacing: 6, children: chips);
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, this.icon, this.color});

  final String text;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = color ?? theme.colorScheme.onSurface.withValues(alpha: 0.72);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: tone),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(color: tone, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
