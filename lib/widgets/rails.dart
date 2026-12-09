import 'package:flutter/material.dart';

import '../app.dart';
import '../data/watch_history.dart';
import '../l10n/l10n.dart';
import '../models.dart';
import 'episode_art.dart';
import 'poster_card.dart';
import 'section_header.dart';

/// A horizontal row of posters: the unit the browsing screens are built from.
class PosterRail extends StatelessWidget {
  const PosterRail({
    super.key,
    required this.title,
    required this.items,
    required this.onTap,
    this.onSeeAll,
  });

  final String title;
  final List<Series> items;
  final ValueChanged<Series> onTap;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final l10n = AppScope.l10nOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final cardWidth = wide ? 148.0 : 112.0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: title,
              onSeeAll: onSeeAll,
              seeAllLabel: l10n.get('see_all'),
            ),
            SizedBox(
              height: cardWidth * 1.5 + 30,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: wide ? 32 : 20),
                itemCount: items.length,
                separatorBuilder: (context, index) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final series = items[index];
                  return PosterCard.forSeries(
                    series,
                    width: cardWidth,
                    onTap: () => onTap(series),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A horizontal row of episodes: landscape art, the series name, the episode
/// number, and the resume position when this device has one.
class EpisodeRail extends StatelessWidget {
  const EpisodeRail({
    super.key,
    required this.title,
    required this.episodes,
    required this.progress,
    required this.onTap,
    this.onSeeAll,
  });

  final String title;
  final List<Episode> episodes;
  final WatchLedger progress;
  final ValueChanged<Episode> onTap;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    if (episodes.isEmpty) return const SizedBox.shrink();
    final l10n = AppScope.l10nOf(context);
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final cardWidth = wide ? 248.0 : 196.0;
        final artHeight = cardWidth * 9 / 16;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(
              title: title,
              onSeeAll: onSeeAll,
              seeAllLabel: l10n.get('see_all'),
            ),
            SizedBox(
              height: artHeight + 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: wide ? 32 : 20),
                itemCount: episodes.length,
                separatorBuilder: (context, index) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final episode = episodes[index];
                  final name = episode.seriesTitle.trim().isNotEmpty
                      ? episode.seriesTitle
                      : episode.title;
                  return SizedBox(
                    width: cardWidth,
                    child: InkWell(
                      onTap: () => onTap(episode),
                      borderRadius: BorderRadius.circular(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            height: artHeight,
                            child: EpisodeArt(
                              episode: episode,
                              progress: progress.progressOf(episode),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            episode.views > 0
                                ? '${l10n.get('series_episode')} ${episode.episodeNumber} · ${L10n.views(episode.views)}'
                                : '${l10n.get('series_episode')} ${episode.episodeNumber}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
