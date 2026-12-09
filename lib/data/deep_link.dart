/// Where a notification points, once the site's scheme URI is parsed.
///
/// The site stores `ramadans://watch/<episode_id>` and `ramadans://series/<id>`
/// and sends null when the stored link is neither. A null or unparseable value
/// is simply not navigable; it is not an error.
class DeepLink {
  const DeepLink._(this.kind, this.id);

  const DeepLink.watch(int id) : this._(DeepLinkKind.watch, id);
  const DeepLink.series(int id) : this._(DeepLinkKind.series, id);

  final DeepLinkKind kind;
  final int id;

  /// Parses a scheme URI. Returns null for anything that is not one of the two
  /// shapes the site documents, including a plain path or a full URL.
  static DeepLink? parse(String? raw) {
    final text = (raw ?? '').trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    if (uri == null || uri.scheme != 'ramadans') return null;
    final segments = <String>[
      if (uri.host.isNotEmpty) uri.host,
      ...uri.pathSegments.where((segment) => segment.isNotEmpty),
    ];
    if (segments.length < 2) return null;
    final id = int.tryParse(segments[1]);
    if (id == null || id <= 0) return null;
    switch (segments[0]) {
      case 'watch':
        return DeepLink.watch(id);
      case 'series':
        return DeepLink.series(id);
      default:
        return null;
    }
  }
}

enum DeepLinkKind { watch, series }
