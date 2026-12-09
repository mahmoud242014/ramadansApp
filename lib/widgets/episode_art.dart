import 'package:flutter/material.dart';

import '../app.dart';
import '../models.dart';
import 'app_image.dart';

/// 16:9 art for an episode.
///
/// The site leaves `thumbnail` empty on many episodes, so this falls back to
/// the series poster and, when that is empty too, to a plain block rather than
/// a broken tile. [progress] is the device-local resume position.
class EpisodeArt extends StatelessWidget {
  const EpisodeArt({
    super.key,
    required this.episode,
    this.poster = '',
    this.radius = 8,
    this.showPlay = true,
    this.progress = 0,
    this.showDuration = true,
  });

  final Episode episode;
  final String poster;
  final double radius;
  final bool showPlay;
  final double progress;
  final bool showDuration;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppScope.l10nOf(context);
    final url = episode.thumbnail.trim().isNotEmpty
        ? episode.thumbnail
        : (episode.seriesPoster.trim().isNotEmpty ? episode.seriesPoster : poster);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (url.trim().isEmpty)
            Container(color: scheme.surface)
          else
            AppImage(url: url),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[Color(0x00000000), Color(0x99000000)],
              ),
            ),
          ),
          if (showPlay)
            const Center(
              child: Icon(
                Icons.play_circle_fill_rounded,
                size: 32,
                color: Color(0xCCFFFFFF),
              ),
            ),
          if (showDuration && episode.duration > 0)
            Positioned(
              bottom: 6,
              right: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '${episode.duration} ${l10n.get('min_short')}',
                  style: const TextStyle(color: Colors.white, fontSize: 10),
                ),
              ),
            ),
          if (progress > 0)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 3,
                backgroundColor: Colors.black.withValues(alpha: 0.45),
                color: scheme.primary,
              ),
            ),
        ],
      ),
    );
  }
}
