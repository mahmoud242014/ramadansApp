import 'package:flutter/material.dart';

import '../models.dart';
import 'app_image.dart';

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
  });

  final String title;
  final String imageUrl;
  final double width;
  final String? rating;
  final int? episodes;
  final String? category;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: width,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 2 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AppImage(url: imageUrl, radius: BorderRadius.circular(12)),
                  if (rating != null)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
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
                          color: scheme.primary.withValues(alpha: 0.9),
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
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            if (category != null && category!.trim().isNotEmpty)
              Text(
                category!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static PosterCard forSeries(Series series, {double width = 128, VoidCallback? onTap}) {
    return PosterCard(
      title: series.title,
      imageUrl: series.posterUrl,
      width: width,
      rating: series.hasRating ? series.ratingLabel : null,
      episodes: series.episodeTotal,
      category: series.category,
      onTap: onTap,
    );
  }

  static PosterCard forSearch(SearchResultItem item, {double width = 128, VoidCallback? onTap}) {
    return PosterCard(
      title: item.title,
      imageUrl: item.poster,
      width: width,
      rating: item.rating > 0 ? item.ratingLabel : null,
      episodes: item.episodes,
      category: item.category,
      onTap: onTap,
    );
  }
}
