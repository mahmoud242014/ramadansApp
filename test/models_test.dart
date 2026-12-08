import 'package:flutter_test/flutter_test.dart';
import 'package:ramadans_app/l10n/l10n.dart';
import 'package:ramadans_app/models.dart';

void main() {
  test('series parses numeric strings and flag ints', () {
    final series = Series.fromJson(<String, dynamic>{
      'id': 58,
      'title': 'كسرة',
      'rating': '10.0',
      'episodes_count': 31,
      'views': 5449837,
      'poster': 'https://example.test/p.jpg',
      'cover_image': '',
      'featured': 1,
      'show_in_marquee': 0,
      'release_year': null,
    });

    expect(series.id, 58);
    expect(series.title, 'كسرة');
    expect(series.rating, 10.0);
    expect(series.hasRating, isTrue);
    expect(series.ratingLabel, '10.0');
    expect(series.imageUrl, 'https://example.test/p.jpg');
    expect(series.featured, isTrue);
    expect(series.inMarquee, isFalse);
    expect(series.episodeTotal, 31);
  });

  test('episode prefers HLS and falls back to the direct file', () {
    final hls = Episode.fromJson(<String, dynamic>{
      'id': 1,
      'series_id': 58,
      'episode_number': 3,
      'video_url': 'https://example.test/3.mp4',
      'hls_url': 'https://example.test/3.m3u8',
    });
    expect(hls.hasHls, isTrue);
    expect(hls.primaryUrl, 'https://example.test/3.m3u8');

    final direct = Episode.fromJson(<String, dynamic>{
      'id': 2,
      'series_id': 58,
      'episode_number': 4,
      'video_url': 'https://example.test/4.mp4',
      'hls_url': null,
      'video_url_720': 'https://example.test/4-720.mp4',
    });
    expect(direct.hasHls, isFalse);
    expect(direct.primaryUrl, 'https://example.test/4.mp4');
    expect(direct.qualities.map((quality) => quality.label).toList(), <String>['720p']);
  });

  test('home payload keeps its sections', () {
    final home = HomeData.fromJson(<String, dynamic>{
      'success': true,
      'site_name': 'Ramadans.site',
      'featured': <dynamic>[
        <String, dynamic>{'id': 1, 'title': 'A', 'show_in_marquee': 1},
      ],
      'series': <dynamic>[
        <String, dynamic>{'id': 1, 'title': 'A', 'show_in_marquee': 1},
        <String, dynamic>{'id': 2, 'title': 'B', 'show_in_marquee': 0},
      ],
      'categories': <dynamic>[
        <String, dynamic>{'id': 70, 'name': 'مسلسلات عربي'},
      ],
      'latest_episodes': <dynamic>[
        <String, dynamic>{'id': 9, 'series_id': 1, 'episode_number': 2},
      ],
    });

    expect(home.siteName, 'Ramadans.site');
    expect(home.featured.length, 1);
    expect(home.series.length, 2);
    expect(home.spotlight.length, 1);
    expect(home.categoryNames, <String>['مسلسلات عربي']);
    expect(home.latestEpisodes.single.episodeNumber, 2);
  });

  test('view counts are shortened like the site shows them', () {
    expect(L10n.views(5449837), '5.4M');
    expect(L10n.views(57680), '58K');
    expect(L10n.views(940), '940');
  });

  test('translations fall back to English', () {
    expect(const L10n('ar').get('nav_home'), 'الرئيسية');
    expect(const L10n('en').get('nav_home'), 'Home');
    expect(const L10n('en').get('missing_key'), 'missing_key');
  });
}
