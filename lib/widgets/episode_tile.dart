import 'package:flutter/material.dart';

import '../app.dart';
import '../l10n/l10n.dart';
import '../models.dart';
import 'app_image.dart';

class EpisodeTile extends StatelessWidget {
  const EpisodeTile({super.key, required this.episode, this.onTap});

  final Episode episode;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppScope.l10nOf(context);
    final title = episode.seriesTitle.trim().isNotEmpty
        ? episode.seriesTitle
        : (episode.title.trim().isNotEmpty ? episode.title : episode.seriesTitle);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 124,
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AppImage(url: episode.thumbnail, radius: BorderRadius.circular(8)),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: Colors.black.withValues(alpha: 0.18),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(Icons.play_circle_fill_rounded,
                          size: 30, color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${l10n.get('series_episode')} ${episode.episodeNumber}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${L10n.views(episode.views)} ${l10n.get('series_views')}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurface.withValues(alpha: 0.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
