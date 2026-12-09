import 'package:flutter/material.dart';

import '../app.dart';
import '../l10n/l10n.dart';
import '../models.dart';
import '../theme/brand.dart';
import 'episode_art.dart';

/// One episode in the list on a series screen.
///
/// [progress] is the resume position this device has for the episode, so the
/// row can say where the visitor got to. It is not a server-side watched flag.
class EpisodeRow extends StatelessWidget {
  const EpisodeRow({
    super.key,
    required this.episode,
    required this.onTap,
    this.poster = '',
    this.progress = 0,
    this.resuming = false,
    this.finished = false,
  });

  final Episode episode;
  final VoidCallback onTap;
  final String poster;
  final double progress;
  final bool resuming;
  final bool finished;

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final meta = <String>[
      if (episode.duration > 0) '${episode.duration} ${l10n.get('min_short')}',
      if (episode.views > 0) '${L10n.views(episode.views)} ${l10n.get('series_views')}',
    ];
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 128,
              height: 72,
              child: EpisodeArt(episode: episode, poster: poster, progress: progress),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        '${l10n.get('series_episode')} ${episode.episodeNumber}',
                        style: const TextStyle(
                          color: Brand.gold,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (finished) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              l10n.get('finished'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.6),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ] else if (resuming) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              l10n.get('in_progress'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.primary,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    episode.title.trim().isEmpty
                        ? '${l10n.get('series_episode')} ${episode.episodeNumber}'
                        : episode.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      meta.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
