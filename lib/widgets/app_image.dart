import 'package:flutter/material.dart';

/// Network image with a branded placeholder, so a slow or missing poster never
/// leaves a blank hole in a grid.
class AppImage extends StatelessWidget {
  const AppImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = BorderRadius.zero,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = Container(
      width: width,
      height: height,
      color: scheme.surface.withValues(alpha: 0.9),
      alignment: Alignment.center,
      child: Icon(
        Icons.movie_outlined,
        size: 22,
        color: scheme.onSurface.withValues(alpha: 0.25),
      ),
    );

    if (url.trim().isEmpty) {
      return ClipRRect(borderRadius: radius, child: placeholder);
    }

    return ClipRRect(
      borderRadius: radius,
      child: Image.network(
        url.trim(),
        width: width,
        height: height,
        fit: fit,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return SizedBox(width: width, height: height, child: placeholder);
        },
        errorBuilder: (context, error, stackTrace) => placeholder,
      ),
    );
  }
}
