import 'package:flutter/material.dart';

import 'data/api_client.dart';
import 'data/auth.dart';
import 'theme/brand.dart';
import 'data/playback.dart';
import 'data/visitor_api.dart';
import 'data/watch_history.dart';
import 'playback/playback_service.dart';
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
    required this.playback,
    required this.history,
    required super.child,
  }) : super(notifier: settings);

  final ApiClient api;
  final AuthService auth;
  final VisitorApi visitor;

  /// The one player the app has; it outlives any screen.
  final PlaybackService playback;

  /// Progress from the site and the device cache, in one place.
  final WatchHistoryService history;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing above this widget');
    return scope!;
  }

  static SettingsController settingsOf(BuildContext context) => of(context).notifier!;

  static L10n l10nOf(BuildContext context) => L10n(settingsOf(context).locale);

  static ApiClient apiOf(BuildContext context) => of(context).api;

  static VisitorApi visitorOf(BuildContext context) => of(context).visitor;

  static PlaybackService playbackOf(BuildContext context) => of(context).playback;

  static WatchHistoryService historyOf(BuildContext context) => of(context).history;
}

class RamadansApp extends StatefulWidget {
  const RamadansApp({super.key, this.api, this.playback});

  /// Injected by main so the player and the screens share one client.
  final ApiClient? api;
  final PlaybackService? playback;

  @override
  State<RamadansApp> createState() => _RamadansAppState();
}

class _RamadansAppState extends State<RamadansApp> {
  final SettingsController _settings = SettingsController();
  late final ApiClient _api = widget.api ?? ApiClient();
  late final HttpAuthService _auth = HttpAuthService(_api);
  late final VisitorApi _visitor = VisitorApi(_api);
  late final PlaybackService _playback = widget.playback ?? PlaybackService(PlaybackApi(_api));
  late final WatchHistoryService _history = WatchHistoryService(_api, _auth);

  @override
  void initState() {
    super.initState();
    _settings.load();
    _auth.restore();
    _playback.positionReporter = _history.report;
    _playback.positionResolver = (int episodeId) async => _history.positionFor(episodeId);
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
      playback: _playback,
      history: _history,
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
