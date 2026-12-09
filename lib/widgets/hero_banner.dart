import 'dart:ui';

import 'package:flutter/material.dart';

import '../app.dart';
import '../models.dart';
import '../theme/brand.dart';
import 'app_image.dart';
import 'favorite_button.dart';

/// The top of the home screen: the title the site marks as featured, over its
/// own art, with the two actions that matter.
///
/// The payload carries no landscape art yet: `cover_image` is the same portrait
/// file as the poster. So the fill is that poster blurred and darkened, and the
/// sharp poster is never stretched. As soon as the site sends `backdrop_image`
/// the same widget uses it full-bleed instead, with no other change.
class HeroBanner extends StatelessWidget {
  const HeroBanner({
    super.key,
    required this.series,
    required this.onPlay,
    required this.onOpen,
    this.busy = false,
    this.resuming = false,
  });

  final Series series;
  final VoidCallback onPlay;
  final VoidCallback onOpen;
  final bool busy;
  final bool resuming;

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final theme = Theme.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final synopsis = series.synopsis;
    return GestureDetector(
      onTap: onOpen,
      behavior: HitTestBehavior.opaque,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (series.hasBackdrop)
            AppImage(url: series.backdrop)
          else
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: Transform.scale(
                scale: 1.18,
                child: AppImage(url: series.imageUrl),
              ),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(gradient: Brand.heroScrim),
          ),
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.fromLTRB(wide ? 48 : 20, 0, wide ? 48 : 20, wide ? 40 : 24),
              child: Align(
                alignment: AlignmentDirectional.bottomStart,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 620 : 560),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _MetaLine(series: series),
                      const SizedBox(height: 8),
                      Text(
                        series.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: (wide ? theme.textTheme.displaySmall : theme.textTheme.headlineMedium)
                            ?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          height: 1.15,
                        ),
                      ),
                      if (synopsis.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          synopsis,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.78),
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          FilledButton.icon(
                            onPressed: busy ? null : onPlay,
                            icon: busy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.black,
                                    ),
                                  )
                                : const Icon(Icons.play_arrow_rounded, size: 26),
                            label: Text(
                              resuming ? l10n.get('hero_continue') : l10n.get('hero_play'),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.black,
                              minimumSize: const Size(0, 46),
                              padding: const EdgeInsets.symmetric(horizontal: 22),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              textStyle: const TextStyle(
                                fontFamily: Brand.fontFamily,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: FavoriteButton(
                              seriesId: series.id,
                              color: Colors.white,
                              label: l10n.get('hero_mylist'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.series});

  final Series series;

  @override
  Widget build(BuildContext context) {
    final parts = <Widget>[];
    void add(Widget widget) {
      if (parts.isNotEmpty) {
        parts.add(const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Text('·', style: TextStyle(color: Color(0x99FFFFFF), fontSize: 12)),
        ));
      }
      parts.add(widget);
    }

    if (series.hasRating) {
      add(Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, size: 14, color: Brand.gold),
          const SizedBox(width: 3),
          Text(
            series.ratingLabel,
            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ));
    }
    if (series.category.trim().isNotEmpty) {
      add(Text(
        series.category,
        style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12, fontWeight: FontWeight.w600),
      ));
    }
    if (series.episodeTotal > 0) {
      add(Text(
        '${series.episodeTotal} ${AppScope.l10nOf(context).get('series_episode')}',
        style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12),
      ));
    }
    if (parts.isEmpty) return const SizedBox.shrink();
    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: parts);
  }
}
