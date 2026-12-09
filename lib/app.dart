import 'package:flutter/material.dart';

import 'data/api_client.dart';
import 'data/auth.dart';
import 'theme/brand.dart';
import 'data/visitor_api.dart';
import 'l10n/l10n.dart';
import 'screens/root_shell.dart';
import 'state/settings.dart';
import 'widgets/update_gate.dart';

/// Holds the long-lived services so any screen can reach them without a
/// dependency-injection package.
class AppScope extends InheritedNotifier<SettingsController> {
  const AppScope({
    super.key,
    required SettingsController settings,
    required this.api,
    required this.auth,
    required this.visitor,
    required super.child,
  }) : super(notifier: settings);

  final ApiClient api;
  final AuthService auth;
  final VisitorApi visitor;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing above this widget');
    return scope!;
  }

  static SettingsController settingsOf(BuildContext context) => of(context).notifier!;

  static L10n l10nOf(BuildContext context) => L10n(settingsOf(context).locale);

  static ApiClient apiOf(BuildContext context) => of(context).api;

  static VisitorApi visitorOf(BuildContext context) => of(context).visitor;
}

class RamadansApp extends StatefulWidget {
  const RamadansApp({super.key});

  @override
  State<RamadansApp> createState() => _RamadansAppState();
}

class _RamadansAppState extends State<RamadansApp> {
  final SettingsController _settings = SettingsController();
  final ApiClient _api = ApiClient();
  late final HttpAuthService _auth = HttpAuthService(_api);
  late final VisitorApi _visitor = VisitorApi(_api);

  @override
  void initState() {
    super.initState();
    _settings.load();
    _auth.restore();
    _api.registerVisit();
  }

  @override
  void dispose() {
    _api.dispose();
    _auth.dispose();
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      settings: _settings,
      api: _api,
      auth: _auth,
      visitor: _visitor,
      child: AnimatedBuilder(
        animation: _settings,
        builder: (context, _) {
          return MaterialApp(
            title: 'Ramadans',
            debugShowCheckedModeBanner: false,
            theme: Brand.theme(brightness: Brightness.light),
            darkTheme: Brand.theme(),
            themeMode: _settings.themeMode,
            builder: (context, child) {
              return Directionality(
                textDirection: _settings.textDirection,
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: UpdateGate(api: _api, child: const RootShell()),
          );
        },
      ),
    );
  }
}
