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
    this.alignment = Alignment.center,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius radius;
  final Alignment alignment;

  /// Screenshot tests run without a network, so the harness paints a
  /// deterministic block instead of a real poster. Null in the running app.
  static Widget Function(String url)? debugArtworkBuilder;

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

    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      return ClipRRect(borderRadius: radius, child: placeholder);
    }

    final harness = debugArtworkBuilder;
    if (harness != null) {
      return ClipRRect(borderRadius: radius, child: harness(trimmed));
    }

    return ClipRRect(
      borderRadius: radius,
      child: Image.network(
        trimmed,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return SizedBox(width: width, height: height, child: placeholder);
        },
        errorBuilder: (context, error, stackTrace) => placeholder,
      ),
    );
  }
}
