import 'package:flutter/material.dart';

import '../app.dart';
import '../data/auth.dart';
import '../theme/brand.dart';
import '../widgets/mini_player.dart';
import 'browse_screen.dart';
import 'home_screen.dart';
import 'latest_screen.dart';
import 'notifications_screen.dart';
import 'search_screen.dart';

/// The five places the app has. The inbox sits on the right with its unread
/// badge, because that is the tab people check without being told to.
class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  static const int _inboxIndex = 4;

  int _index = 0;
  int _unread = 0;
  AuthService? _auth;

  static const List<Widget> _screens = <Widget>[
    HomeScreen(),
    BrowseScreen(),
    SearchScreen(),
    LatestScreen(),
    NotificationsScreen(),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_auth == null) {
      _auth = AppScope.of(context).auth;
      _auth!.session.addListener(_onSessionChanged);
      _refreshUnread();
    }
  }

  @override
  void dispose() {
    _auth?.session.removeListener(_onSessionChanged);
    super.dispose();
  }

  void _onSessionChanged() => _refreshUnread();

  Future<void> _refreshUnread() async {
    final auth = _auth;
    if (auth == null) return;
    final api = AppScope.of(context).api;
    final token = auth.session.value?.token;
    if (token == null) {
      if (mounted && _unread != 0) setState(() => _unread = 0);
      return;
    }
    try {
      final state = await api.fetchUnread(token: token);
      if (!mounted) return;
      setState(() => _unread = state.unreadCount);
    } catch (_) {
      // A badge that cannot load is not worth an error.
    }
  }

  void _select(int value) {
    final leaving = _index == _inboxIndex && value != _inboxIndex;
    setState(() => _index = value);
    if (leaving) _refreshUnread();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final badge = _unread > 99 ? '99+' : '$_unread';
    Widget bell(IconData icon) => Badge(
          isLabelVisible: _unread > 0,
          label: Text(badge),
          backgroundColor: scheme.primary,
          textColor: Colors.black,
          child: Icon(icon),
        );
    return Scaffold(
      body: IndexedStack(index: _index, children: _screens),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const MiniPlayer(),
          NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _select,
            height: 66,
            backgroundColor: Brand.surface,
            surfaceTintColor: Colors.transparent,
            indicatorColor: scheme.primary.withValues(alpha: 0.14),
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: <NavigationDestination>[
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                selectedIcon: const Icon(Icons.home_rounded),
                label: l10n.get('nav_home'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.grid_view_outlined),
                selectedIcon: const Icon(Icons.grid_view_rounded),
                label: l10n.get('nav_browse'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.search_rounded),
                selectedIcon: const Icon(Icons.search_rounded),
                label: l10n.get('nav_search'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.play_circle_outline_rounded),
                selectedIcon: const Icon(Icons.play_circle_fill_rounded),
                label: l10n.get('nav_latest'),
              ),
              NavigationDestination(
                icon: bell(Icons.notifications_none_rounded),
                selectedIcon: bell(Icons.notifications_rounded),
                label: l10n.get('nav_notifications'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
