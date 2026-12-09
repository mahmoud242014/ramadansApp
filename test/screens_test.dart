import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ramadans_app/app.dart';
import 'package:ramadans_app/data/api_client.dart';
import 'package:ramadans_app/data/auth.dart';
import 'package:ramadans_app/data/playback.dart';
import 'package:ramadans_app/data/visitor_api.dart';
import 'package:ramadans_app/data/watch_history.dart';
import 'package:ramadans_app/models.dart';
import 'package:ramadans_app/playback/playback_service.dart';
import 'package:ramadans_app/screens/root_shell.dart';
import 'package:ramadans_app/screens/search_screen.dart';
import 'package:ramadans_app/screens/series_screen.dart';
import 'package:ramadans_app/state/settings.dart';
import 'package:ramadans_app/theme/brand.dart';
import 'package:ramadans_app/widgets/app_image.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Renders the browsing screens at phone and tablet width so the shape can be
/// looked at before anyone installs a build.
///
/// The artwork in these images is a stand-in: a widget test has no network, so
/// every poster is a tinted block derived from its URL. Everything else is the
/// real widget tree against payloads shaped like the live ones.

Map<String, dynamic> seriesJson(
  int id,
  String title,
  String category, {
  double rating = 8.5,
  int episodes = 30,
  int views = 120000,
  String description = '',
  String sub = '',
}) {
  return <String, dynamic>{
    'id': id,
    'title': title,
    'description': description.isEmpty ? title : description,
    'category': category,
    'sub_category': sub,
    'genre': null,
    'rating': rating.toStringAsFixed(1),
    'duration': 45,
    'episodes_count': episodes,
    'poster': 'https://ramadans.site/uploads/images/image_$id.jpg',
    'cover_image': 'https://ramadans.site/uploads/images/image_$id.jpg',
    'release_year': null,
    'status': 'active',
    'is_active': '1',
    'featured': 1,
    'show_in_marquee': 0,
    'views': views,
  };
}

Map<String, dynamic> episodeJson(
  int id,
  int number, {
  String seriesTitle = 'كسرة',
  int duration = 45,
  int views = 57680,
}) {
  return <String, dynamic>{
    'id': id,
    'series_id': 58,
    'episode_number': number,
    'title': 'من مسلسل $seriesTitle',
    'description': '',
    'video_url': 'https://example.test/$id.mp4',
    'hls_url': 'None',
    'thumbnail': '',
    'duration': duration,
    'views': views,
    'video_type': 'mp4',
    'series_title': seriesTitle,
    'series_poster': 'https://ramadans.site/uploads/images/image_58.jpg',
  };
}

Map<String, dynamic> homePayload() {
  final featured = <Map<String, dynamic>>[
    seriesJson(
      58,
      'كسرة',
      'مسلسلات عربي',
      rating: 10,
      episodes: 31,
      views: 842000,
      description:
          'بيت واحد تفرّق أهله، وثلاثة أجيال تحاول لمّ الشمل من جديد في حكاية عن الغياب والعودة.',
    ),
    seriesJson(53, 'مولانا', 'مسلسلات عربي', rating: 8.9, episodes: 30, views: 640000),
    seriesJson(49, 'حامض حلو ج7', 'مسلسلات عربي', rating: 8.2, episodes: 20, views: 512000),
  ];
  final catalogue = <Map<String, dynamic>>[
    ...featured,
    seriesJson(57, 'يوميات رجل متزوج ج2', 'مسلسلات عربي', rating: 7.9, episodes: 24, views: 310000),
    seriesJson(50, 'حمدية', 'مسلسلات عربي', rating: 7.4, episodes: 30, views: 288000),
    seriesJson(47, 'باب الحارة', 'مسلسلات عربي', rating: 8.8, episodes: 32, views: 921000),
    seriesJson(88, 'A Quiet Place', 'افلام اجنبي', rating: 7.6, episodes: 1, views: 190000),
    seriesJson(91, 'Oppenheimer', 'افلام اجنبي', rating: 8.4, episodes: 1, views: 402000),
    seriesJson(95, 'Dune', 'افلام اجنبي', rating: 8.1, episodes: 1, views: 377000),
    seriesJson(33, 'الفيل الأزرق', 'افلام عربي', rating: 8.0, episodes: 1, views: 265000),
    seriesJson(36, 'كيرة والجن', 'افلام عربي', rating: 7.8, episodes: 1, views: 233000),
    seriesJson(39, 'العارف', 'افلام عربي', rating: 7.1, episodes: 1, views: 154000),
    seriesJson(70, 'برنامج الحكاية', 'برامج', rating: 7.0, episodes: 120, views: 98000),
    seriesJson(72, 'ستوديو التاسعة', 'برامج', rating: 6.8, episodes: 200, views: 76000),
    seriesJson(74, 'ساعة مع', 'برامج', rating: 6.5, episodes: 60, views: 54000),
  ];
  return <String, dynamic>{
    'success': true,
    'site_name': 'Ramadans.site',
    'featured': featured,
    'series': catalogue,
    'categories': <Map<String, dynamic>>[
      {'id': 73, 'name': 'مسلسلات عربي'},
      {'id': 72, 'name': 'افلام اجنبي'},
      {'id': 71, 'name': 'افلام عربي'},
      {'id': 75, 'name': 'برامج'},
    ],
    'latest_episodes': <Map<String, dynamic>>[
      episodeJson(6200, 31),
      episodeJson(6201, 30, views: 41200),
      episodeJson(6202, 12, seriesTitle: 'مولانا', views: 38800),
      episodeJson(6203, 11, seriesTitle: 'مولانا', views: 30100),
      episodeJson(6204, 1, seriesTitle: 'Oppenheimer', duration: 180, views: 90210),
      episodeJson(6205, 2, seriesTitle: 'Dune', duration: 155, views: 77120),
    ],
  };
}

Map<String, dynamic> detailPayload() {
  return <String, dynamic>{
    'success': true,
    'data': <String, dynamic>{
      'series': seriesJson(
        58,
        'كسرة',
        'مسلسلات عربي',
        rating: 10,
        episodes: 8,
        views: 842000,
        sub: 'دراما',
        description:
            'بيت واحد تفرّق أهله، وثلاثة أجيال تحاول لمّ الشمل من جديد في حكاية عن الغياب والعودة، عن الأم التي تنتظر وعن الأبناء الذين نسوا الطريق.',
      ),
      'episodes': <Map<String, dynamic>>[
        for (var i = 1; i <= 8; i++) episodeJson(6190 + i, i, views: 57680 - i * 1200),
      ],
    },
  };
}

List<Map<String, dynamic>> searchPayload() {
  const titles = <String>[
    'كسرة',
    'حامض حلو ج7',
    'مولانا',
    'حمدية',
    'باب الحارة',
    'الاختيار',
    'الفيل الأزرق',
    'كيرة والجن',
    'العارف',
  ];
  return <Map<String, dynamic>>[
    for (var i = 0; i < titles.length; i++)
      <String, dynamic>{
        'id': 500 + i,
        'title': titles[i],
        'poster': 'https://ramadans.site/uploads/images/image_${500 + i}.jpg',
        'category': i < 6 ? 'مسلسلات عربي' : 'افلام عربي',
        'rating': 8.0 + i * 0.1,
        'episodes': 30 - i,
      },
  ];
}

http.Response _json(Object body) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      200,
      headers: <String, String>{'content-type': 'application/json; charset=utf-8'},
    );

Future<http.Response> _route(http.Request request) async {
  final path = request.url.path;
  if (path.endsWith('app-home.php')) return _json(homePayload());
  if (path.endsWith('get-series-details.php')) return _json(detailPayload());
  if (path.endsWith('search-api.php') || path.endsWith('search-suggest.php')) {
    return _json(<String, dynamic>{'success': true, 'results': searchPayload()});
  }
  if (path.endsWith('notifications.php')) {
    if (request.url.queryParameters['action'] == 'unread') {
      return _json(<String, dynamic>{
        'success': true,
        'data': <String, dynamic>{'unread_count': 3, 'muted': false},
      });
    }
    return _json(<String, dynamic>{
      'success': true,
      'data': <String, dynamic>{
        'items': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 1,
            'title': 'حلقة جديدة من كسرة',
            'message': 'الحلقة 31 متاحة الآن',
            'type': 'new_episode',
            'is_read': 0,
            'created_at': '2026-12-08 21:10:00',
          },
        ],
        'unread_count': 3,
        'muted': false,
        'has_more': false,
      },
    });
  }
  if (path.endsWith('history.php')) {
    return _json(<String, dynamic>{
      'success': true,
      'data': <Map<String, dynamic>>[
        <String, dynamic>{
          'episode_id': 6193,
          'series_id': 58,
          'series_title': 'كسرة',
          'episode_number': 3,
          'episode_title': 'من مسلسل كسرة',
          'poster': 'https://ramadans.site/uploads/images/image_58.jpg',
          'thumbnail': '',
          'duration_minutes': 45,
          'last_position': 900,
          'progress_percent': 33,
          'finished': false,
          'updated_at': '2026-12-08 22:40:00',
        },
        <String, dynamic>{
          'episode_id': 6196,
          'series_id': 58,
          'series_title': 'كسرة',
          'episode_number': 6,
          'episode_title': 'من مسلسل كسرة',
          'poster': 'https://ramadans.site/uploads/images/image_58.jpg',
          'thumbnail': '',
          'duration_minutes': 45,
          'last_position': 2690,
          'progress_percent': 99,
          'finished': true,
          'updated_at': '2026-12-08 22:10:00',
        },
        <String, dynamic>{
          'episode_id': 6202,
          'series_id': 53,
          'series_title': 'مولانا',
          'episode_number': 12,
          'episode_title': 'من مسلسل مولانا',
          'poster': 'https://ramadans.site/uploads/images/image_53.jpg',
          'thumbnail': '',
          'duration_minutes': 45,
          'last_position': 600,
          'progress_percent': 22,
          'finished': false,
          'updated_at': '2026-12-08 21:05:00',
        },
      ],
    });
  }
  if (path.endsWith('favorites.php')) {
    return _json(<String, dynamic>{
      'success': true,
      'data': <String, dynamic>{'items': <Map<String, dynamic>>[], 'total': 0},
    });
  }
  if (path.endsWith('comments.php')) {
    return _json(<String, dynamic>{
      'success': true,
      'data': <String, dynamic>{'comments': <Map<String, dynamic>>[], 'total': 0},
    });
  }
  if (path.endsWith('ads.php')) {
    return _json(<String, dynamic>{
      'success': true,
      'data': <String, dynamic>{'items': <Map<String, dynamic>>[]},
    });
  }
  if (path.endsWith('series.php')) {
    return _json(<String, dynamic>{
      'success': true,
      'data': <String, dynamic>{
        'series': homePayload()['series'],
        'page': 1,
        'per_page': 20,
        'total': 14,
        'has_more': false,
      },
    });
  }
  if (path.endsWith('get-subcategories.php')) {
    return _json(<String, dynamic>{'success': true, 'data': <String>[]});
  }
  if (path.endsWith('config.php')) {
    return _json(<String, dynamic>{
      'success': true,
      'data': <String, dynamic>{'min_version': '1.0.0', 'force_update': false},
    });
  }
  return _json(<String, dynamic>{'success': true, 'data': <String, dynamic>{}});
}

Future<void> loadBrandFonts() async {
  final loader = FontLoader('Cairo');
  for (final weight in <String>['400', '600', '700', '900']) {
    loader.addFont(rootBundle.load('assets/fonts/Cairo-$weight.ttf'));
  }
  await loader.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

void main() {
  setUpAll(() async {
    autoUpdateGoldenFiles = true;
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadBrandFonts();
    AppImage.debugArtworkBuilder = (String url) {
      final hue = (url.hashCode.abs() % 360).toDouble();
      final top = HSVColor.fromAHSV(1, hue, 0.42, 0.34).toColor();
      final bottom = HSVColor.fromAHSV(1, (hue + 26) % 360, 0.55, 0.12).toColor();
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[top, bottom],
          ),
        ),
      );
    };
  });

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'locale': 'ar',
      'ramadans.watch.position.6193': 900,
      'ramadans.watch.position.6202': 600,
    });
  });

  Future<void> pump(WidgetTester tester, Size size, Widget child) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = ApiClient(
      baseUrl: 'https://example.test/api',
      httpClient: MockClient(_route),
    );
    final auth = HttpAuthService(api);
    await auth.adoptSession('test-token', '01146948989', name: 'Mahmoud');
    final settings = SettingsController();
    await settings.load();
    await tester.pumpWidget(
      AppScope(
        settings: settings,
        api: api,
        auth: auth,
        visitor: VisitorApi(api),
        playback: PlaybackService(PlaybackApi(api)),
        history: WatchHistoryService(api, auth),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: Brand.theme(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: child,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('home at phone width', (tester) async {
    await pump(tester, const Size(390, 844), const RootShell());
    await expectLater(find.byType(RootShell), matchesGoldenFile('goldens/home_phone.png'));
  });

  testWidgets('home at tablet width', (tester) async {
    await pump(tester, const Size(1280, 800), const RootShell());
    await expectLater(find.byType(RootShell), matchesGoldenFile('goldens/home_tablet.png'));
  });

  testWidgets('series detail at phone width', (tester) async {
    await pump(
      tester,
      const Size(390, 1180),
      SeriesScreen(series: Series.fromJson(seriesJson(58, 'كسرة', 'مسلسلات عربي'))),
    );
    await expectLater(find.byType(SeriesScreen), matchesGoldenFile('goldens/series_phone.png'));
  });

  testWidgets('series detail at tablet width', (tester) async {
    await pump(
      tester,
      const Size(1280, 800),
      SeriesScreen(series: Series.fromJson(seriesJson(58, 'كسرة', 'مسلسلات عربي'))),
    );
    await expectLater(find.byType(SeriesScreen), matchesGoldenFile('goldens/series_tablet.png'));
  });

  testWidgets('search results at phone width', (tester) async {
    await pump(tester, const Size(390, 844), const SearchScreen());
    await tester.enterText(find.byType(TextField), 'كسرة');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(SearchScreen), matchesGoldenFile('goldens/search_phone.png'));
  });

  testWidgets('search results at tablet width', (tester) async {
    await pump(tester, const Size(1280, 800), const SearchScreen());
    await tester.enterText(find.byType(TextField), 'كسرة');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(SearchScreen), matchesGoldenFile('goldens/search_tablet.png'));
  });
}
