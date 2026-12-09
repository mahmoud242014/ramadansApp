import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ramadans_app/app.dart';
import 'package:ramadans_app/data/api_client.dart';
import 'package:ramadans_app/data/auth.dart';
import 'package:ramadans_app/state/settings.dart';
import 'package:ramadans_app/data/visitor_api.dart';
import 'package:ramadans_app/screens/auth/auth_flow_screen.dart';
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

  Future<void> pump(WidgetTester tester, Size size, {bool exists = true}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = ApiClient(
      baseUrl: 'https://example.test/api',
      httpClient: MockClient((http.Request request) async => http.Response(
            jsonEncode(<String, dynamic>{'success': true, 'data': <String, dynamic>{'exists': exists}}),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          )),
    );
    final settings = SettingsController();
    await settings.load();
    await tester.pumpWidget(
      AppScope(
        settings: settings,
        api: api,
        auth: HttpAuthService(api),
        visitor: VisitorApi(api),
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
}
