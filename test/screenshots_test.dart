import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ramadans_app/app.dart';
import 'package:ramadans_app/models.dart';
import 'package:ramadans_app/data/api_client.dart';
import 'package:ramadans_app/data/auth.dart';
import 'package:ramadans_app/state/settings.dart';
import 'package:ramadans_app/data/playback.dart';
import 'package:ramadans_app/data/visitor_api.dart';
import 'package:ramadans_app/data/watch_history.dart';
import 'package:ramadans_app/playback/playback_service.dart';
import 'package:ramadans_app/screens/auth/auth_flow_screen.dart';
import 'package:ramadans_app/screens/watch_screen.dart';
import 'package:ramadans_app/theme/brand.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Renders the auth flow at phone and tablet widths so the layout can be looked
/// at, not just asserted on. Run with --update-goldens to refresh the images.
Future<void> loadBrandFonts() async {
  final loader = FontLoader('Cairo');
  for (final weight in <String>['400', '600', '700', '900']) {
    loader.addFont(rootBundle.load('assets/fonts/Cairo-$weight.ttf'));
  }
  await loader.load();
  // Icons come from their own font; without it every icon renders as a box in
  // the golden and the screenshot stops telling the truth.
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

void main() {
  setUpAll(() async {
    // Write the screenshots instead of comparing them: they are for a human to
    // look at, and the repo should not carry PNG binaries that every UI change
    // has to regenerate. A layout overflow still fails the test.
    autoUpdateGoldenFiles = true;
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadBrandFonts();
  });

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{'locale': 'ar'});
  });

  Future<void> pump(WidgetTester tester, Size size,
      {bool exists = true}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = ApiClient(
      baseUrl: 'https://example.test/api',
      httpClient: MockClient((http.Request request) async => http.Response(
            jsonEncode(<String, dynamic>{
              'success': true,
              'data': <String, dynamic>{'exists': exists}
            }),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          )),
    );
    final settings = SettingsController();
    await settings.load();
    final auth = HttpAuthService(api);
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
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: AuthFlowScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('auth flow at phone width', (tester) async {
    await pump(tester, const Size(390, 844));
    await expectLater(
      find.byType(AuthFlowScreen),
      matchesGoldenFile('goldens/auth_phone.png'),
    );
  });

  testWidgets('auth flow at tablet width', (tester) async {
    await pump(tester, const Size(1280, 800));
    await expectLater(
      find.byType(AuthFlowScreen),
      matchesGoldenFile('goldens/auth_tablet.png'),
    );
  });

  testWidgets('pin step for a returning visitor', (tester) async {
    await pump(tester, const Size(390, 844));
    await tester.enterText(find.byType(TextField).last, '1146948989');
    await tester.tap(find.text('متابعة'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(AuthFlowScreen),
      matchesGoldenFile('goldens/auth_pin.png'),
    );
  });

  testWidgets('register step for a new number', (tester) async {
    await pump(tester, const Size(390, 1180), exists: false);
    await tester.enterText(find.byType(TextField).last, '1146948989');
    await tester.tap(find.text('متابعة'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(AuthFlowScreen),
      matchesGoldenFile('goldens/auth_register.png'),
    );
  });

  /// Mounts the player against a canned playback answer. These are state
  /// renders, not playback frames: no video decoder runs in a widget test, so
  /// what they show is the player's own UI in each state.
  Future<void> pumpPlayer(
    WidgetTester tester,
    Size size, {
    required String body,
    int status = 200,
    bool slow = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = ApiClient(
      baseUrl: 'https://example.test/api',
      httpClient: MockClient((http.Request request) async {
        if (slow) {
          await Future<void>.delayed(const Duration(milliseconds: 1200));
        }
        return http.Response.bytes(utf8.encode(body), status,
            headers: <String, String>{
              'content-type': 'application/json; charset=utf-8'
            });
      }),
    );
    final settings = SettingsController();
    await settings.load();
    final episode = Episode.fromJson(<String, dynamic>{
      'id': 67141,
      'series_id': 900,
      'episode_number': 4,
      'title': 'من مسلسل A Tale of Two Cities مترجم الموسم الأول',
      'description': 'حلقة تجريبية لعرض شكل المشغل.',
      'video_url': '',
      'thumbnail': '',
      'duration': 42,
      'views': 12000,
      'video_type': 'hls',
      'series_title': 'A Tale of Two Cities',
      'series_poster': '',
    });
    final auth = HttpAuthService(api);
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
            child: WatchScreen(episode: episode),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  const String embedBody =
      '{"success":true,"data":{"episode_id":61300,"kind":"embed","url":"https://1vid.xyz/embed-9k0zks9jl6si.html","type":"text/html","fallback_url":"","title":"t","episode_number":1}}';

  testWidgets('player embed state at phone width', (tester) async {
    await pumpPlayer(tester, const Size(390, 844), body: embedBody);
    await expectLater(find.byType(WatchScreen),
        matchesGoldenFile('goldens/player_embed.png'));
  });

  testWidgets('player failed state at phone width', (tester) async {
    await pumpPlayer(tester, const Size(390, 844),
        status: 422,
        body:
            '{"success":false,"error":{"code":"NO_PLAYBACK_SOURCE","message":"no source"}}');
    await expectLater(find.byType(WatchScreen),
        matchesGoldenFile('goldens/player_failed.png'));
  });

  testWidgets('player loading state at phone width', (tester) async {
    await pumpPlayer(tester, const Size(390, 844), slow: true, body: embedBody);
    await expectLater(find.byType(WatchScreen),
        matchesGoldenFile('goldens/player_loading.png'));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('player embed state at tablet width', (tester) async {
    await pumpPlayer(tester, const Size(1280, 800), body: embedBody);
    await expectLater(find.byType(WatchScreen),
        matchesGoldenFile('goldens/player_embed_tablet.png'));
  });
}
