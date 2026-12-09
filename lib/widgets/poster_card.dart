import 'package:flutter/material.dart';

import '../models.dart';
import 'app_image.dart';

/// One poster in a rail or a grid. In a rail the art carries the title, so the
/// card keeps its text to one line and lets the artwork do the work.
class PosterCard extends StatelessWidget {
  const PosterCard({
    super.key,
    required this.title,
    required this.imageUrl,
    this.width = 128,
    this.rating,
    this.episodes,
    this.category,
    this.onTap,
    this.showTitle = true,
    this.progress = 0,
  });

  final String title;
  final String imageUrl;
  final double width;
  final String? rating;
  final int? episodes;
  final String? category;
  final VoidCallback? onTap;
  final bool showTitle;

  /// 0..1, drawn along the bottom of the art. Local resume progress only.
  final double progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: width,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: 2 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AppImage(url: imageUrl, radius: BorderRadius.circular(10)),
                  if (rating != null)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.star_rounded, size: 12, color: Color(0xFFFFD700)),
                            const SizedBox(width: 2),
                            Text(
                              rating!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (episodes != null && episodes! > 0)
                    Positioned(
                      bottom: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$episodes',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  if (progress > 0)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10)),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 3,
                          backgroundColor: Colors.black.withValues(alpha: 0.45),
                          color: scheme.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (showTitle) ...[
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static PosterCard forSeries(
    Series series, {
    double width = 128,
    bool showTitle = true,
    VoidCallback? onTap,
  }) {
    return PosterCard(
      title: series.title,
      imageUrl: series.posterUrl,
      width: width,
      rating: series.hasRating ? series.ratingLabel : null,
      episodes: series.episodeTotal,
      category: series.category,
      showTitle: showTitle,
      onTap: onTap,
    );
  }

  static PosterCard forSearch(
    SearchResultItem item, {
    double width = 128,
    bool showTitle = true,
    VoidCallback? onTap,
  }) {
    return PosterCard(
      title: item.title,
      imageUrl: item.poster,
      width: width,
      rating: item.rating > 0 ? item.ratingLabel : null,
      episodes: item.episodes,
      category: item.category,
      showTitle: showTitle,
      onTap: onTap,
    );
  }
}
