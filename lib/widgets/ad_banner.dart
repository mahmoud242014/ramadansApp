import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app.dart';
import '../models.dart';

/// The site serves its ad slots as AdSense script tags, which cannot run inside
/// a native app. Only image ads are rendered; when a slot holds a script the
/// widget takes no space at all instead of showing an empty box.
class AdBanner extends StatefulWidget {
  const AdBanner({super.key, this.placement = 'header'});

  /// Which slot this banner fills: header, player_side, player_bottom, footer.
  final String placement;

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  List<Ad> _ads = <Ad>[];
  bool _requested = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_requested) return;
    _requested = true;
    final api = AppScope.apiOf(context);
    api.fetchAds().then((ads) {
      if (!mounted) return;
      setState(() => _ads = ads);
    }).catchError((Object _) {
      if (!mounted) return;
      setState(() => _ads = <Ad>[]);
    });
  }

  @override
  Widget build(BuildContext context) {
    Ad? chosen;
    for (final ad in _ads) {
      if (ad.placement.isNotEmpty && ad.placement != widget.placement) continue;
      if (ad.imageUrl != null) {
        chosen = ad;
        break;
      }
    }
    final imageUrl = chosen?.imageUrl;
    if (imageUrl == null) return const SizedBox.shrink();
    final target = chosen?.targetUrl;
    final creative = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        imageUrl,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) => const SizedBox.shrink(),
      ),
    );
    // A creative without a click_url stays inert rather than pretending to be a
    // link. With one, it opens in the phone's browser, never inside the app.
    final tappable = target == null
        ? creative
        : GestureDetector(
            onTap: () => launchUrl(Uri.parse(target), mode: LaunchMode.externalApplication),
            child: creative,
          );

    final l10n = AppScope.l10nOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.get('ad_label'),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
                ),
          ),
          const SizedBox(height: 6),
          tappable,
        ],
      ),
    );
  }
}
