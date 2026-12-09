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

  test('catalogue page parses series.php and knows when more pages exist', () {
    final page = CataloguePage.fromJson(<String, dynamic>{
      'success': true,
      'data': {
        'items': [
          {
            'series_id': 58,
            'title': 'كسرة',
            'rating': '10.0',
            'views': 5449837,
            'episodes_count': 31,
            'poster': 'https://example.test/p.jpg',
          },
        ],
        'page': 1,
        'per_page': 20,
        'total': 2968,
      },
    });

    expect(page.items.single.id, 58);
    expect(page.items.single.rating, 10.0);
    expect(page.total, 2968);
    expect(page.page, 1);
    expect(page.hasMore, isTrue);
  });

  test('spotlight falls back to the most watched when the marquee is empty', () {
    final home = HomeData.fromJson(<String, dynamic>{
      'site_name': 'Ramadans.site',
      'featured': const <dynamic>[],
      'categories': const <dynamic>[],
      'latest_episodes': const <dynamic>[],
      'series': <dynamic>[
        {'id': 1, 'title': 'a', 'views': 100, 'show_in_marquee': 0},
        {'id': 2, 'title': 'b', 'views': 900, 'show_in_marquee': 0},
        {'id': 3, 'title': 'c', 'views': 500, 'show_in_marquee': 0},
      ],
    });

    expect(home.spotlight.length, 3);
    expect(home.spotlight.first.id, 2);
  });

  test('spotlight still prefers series the site flags for the marquee', () {
    final home = HomeData.fromJson(<String, dynamic>{
      'site_name': 'Ramadans.site',
      'featured': const <dynamic>[],
      'categories': const <dynamic>[],
      'latest_episodes': const <dynamic>[],
      'series': <dynamic>[
        {'id': 1, 'title': 'a', 'views': 100, 'show_in_marquee': 0},
        {'id': 2, 'title': 'b', 'views': 900, 'show_in_marquee': 1},
      ],
    });

    expect(home.spotlight.length, 1);
    expect(home.spotlight.single.id, 2);
  });

  test('image ad creatives from ads.php expose an image and a click target', () {
    final ad = Ad.fromJson(<String, dynamic>{
      'id': 3,
      'title': 'Banner',
      'image_url': 'https://example.test/a.png',
      'click_url': 'https://example.test/offer',
      'placement': 'header',
      'position': 1,
      'width': 320,
      'height': 100,
    });

    expect(ad.imageUrl, 'https://example.test/a.png');
    expect(ad.targetUrl, 'https://example.test/offer');
    expect(ad.placement, 'header');
  });

  test('a script ad carries no image, so the slot hides itself', () {
    final ad = Ad.fromJson(<String, dynamic>{
      'id': 4,
      'title': 'AdSense',
      'ad_type': 'script',
      'content': '<script async src="//pagead2.googlesyndication.com/x.js"></script>',
    });

    expect(ad.isScript, isTrue);
    expect(ad.imageUrl, isNull);
  });

  test('versions compare numerically, build suffix ignored', () {
    expect(compareVersions('1.0.0', '1.0.0 (1)'), 0);
    expect(compareVersions('1.0.0', '1.0.1'), -1);
    expect(compareVersions('1.10.0', '1.9.9'), 1);
    expect(compareVersions('2.0', '1.99.99'), 1);
  });

  test('config blocks only when the build is below the floor or forced', () {
    const open = AppConfigInfo(
      minVersion: '1.0.0',
      latestVersion: '1.1.0',
      forceUpdate: false,
      features: AppFeatures(),
    );
    expect(open.blocks('1.0.0 (1)'), isFalse);
    expect(open.blocks('0.9.9'), isTrue);

    const forced = AppConfigInfo(
      minVersion: '1.0.0',
      latestVersion: '1.1.0',
      forceUpdate: true,
      features: AppFeatures(),
    );
    expect(forced.blocks('1.0.0 (1)'), isTrue);

    const noFloor = AppConfigInfo(
      minVersion: '',
      latestVersion: '',
      forceUpdate: false,
      features: AppFeatures(),
    );
    expect(noFloor.blocks('0.0.1'), isFalse);
  });

  test('config parses the live shape', () {
    final config = AppConfigInfo.fromJson(<String, dynamic>{
      'success': true,
      'data': <String, dynamic>{
        'min_app_version': '1.0.0',
        'latest_app_version': '1.0.0',
        'force_update': false,
        'features': <String, dynamic>{
          'comments': true,
          'tickets': true,
          'notifications': true,
          'favorites': true,
        },
        'announcement': null,
      },
    });

    expect(config.minVersion, '1.0.0');
    expect(config.forceUpdate, isFalse);
    expect(config.features.comments, isTrue);
    expect(config.announcement, isNull);
  });

  test('comments parse the live envelope, including an empty list', () {
    final empty = CommentsPage.fromJson(<String, dynamic>{
      'success': true,
      'data': <String, dynamic>{
        'hidden': false,
        'comments': <dynamic>[],
        'total': 0,
        'page': 1,
        'per_page': 30,
        'next_after_id': null,
      },
    });
    expect(empty.comments, isEmpty);
    expect(empty.total, 0);
    expect(empty.hidden, isFalse);
    expect(empty.hasMore, isFalse);

    final page = CommentsPage.fromJson(<String, dynamic>{
      'success': true,
      'data': <String, dynamic>{
        'hidden': false,
        'comments': <dynamic>[
          {
            'id': 7,
            'author': 'محمود',
            'body': 'حلقة رائعة',
            'created_at': '2026-12-01 21:30:00',
            'likes': 3,
          },
        ],
        'total': 1,
        'page': 1,
        'per_page': 30,
        'next_after_id': 7,
      },
    });
    expect(page.comments.single.author, 'محمود');
    expect(page.comments.single.body, 'حلقة رائعة');
    expect(page.comments.single.createdAt?.year, 2026);
    expect(page.hasMore, isTrue);
    expect(page.nextAfterId, 7);
  });
}
