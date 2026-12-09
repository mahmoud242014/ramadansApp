import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app.dart';
import '../data/api_client.dart';
import '../data/deep_link.dart';
import '../models.dart';
import 'series_screen.dart';
import 'watch_screen.dart';

/// The visitor's inbox.
///
/// A tap always goes somewhere: the episode or series the deep link names, or,
/// when the link is missing, unknown, or points at something the site no longer
/// has, a screen that says so and offers the site link. A dead tap is worse than
/// a plain "no longer available".
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final ScrollController _scroll = ScrollController();

  final List<AppNotification> _items = <AppNotification>[];
  bool _loading = false;
  bool _loadingMore = false;
  bool _muted = false;
  int _unread = 0;
  bool _hasMore = true;
  String? _error;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) _loadMore();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String? get _token => AppScope.of(context).auth.session.value?.token;

  Future<void> _reload() async {
    final token = _token;
    if (token == null) {
      setState(() => _error = 'sign-in required');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await AppScope.of(context).api.fetchNotifications(token: token);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _muted = page.muted;
        _unread = page.unreadCount;
        _hasMore = page.items.length >= 30;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    }
  }

  Future<void> _loadMore() async {
    final token = _token;
    if (token == null || _loading || _loadingMore || !_hasMore || _items.isEmpty) return;
    setState(() => _loadingMore = true);
    try {
      final page = await AppScope.of(context).api.fetchNotifications(
        token: token,
        afterId: _items.last.id,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items.where(
          (next) => !_items.any((existing) => existing.id == next.id),
        ));
        _unread = page.unreadCount;
        _muted = page.muted;
        _hasMore = page.items.length >= 30;
        _loadingMore = false;
      });
    } on ApiException {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _markAllRead() async {
    final token = _token;
    if (token == null) return;
    try {
      await AppScope.of(context).api.markNotificationsRead(token: token, all: true);
      if (!mounted) return;
      setState(() {
        _unread = 0;
        for (var i = 0; i < _items.length; i++) {
          _items[i] = _items[i].copyWith(isRead: true);
        }
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _markOneRead(AppNotification item) async {
    final token = _token;
    if (token == null || item.isRead) return;
    try {
      await AppScope.of(context).api.markNotificationsRead(token: token, ids: <int>[item.id]);
      if (!mounted) return;
      setState(() {
        final index = _items.indexWhere((each) => each.id == item.id);
        if (index >= 0) _items[index] = _items[index].copyWith(isRead: true);
        if (_unread > 0) _unread--;
      });
    } on ApiException {
      // The tap already went where it was going; a failed read receipt is quiet.
    }
  }

  Future<void> _open(AppNotification item) async {
    if (_opening) return;
    setState(() => _opening = true);
    final api = AppScope.of(context).api;
    final navigator = Navigator.of(context);
    unawaited(_markOneRead(item));
    final link = DeepLink.parse(item.deepLink);
    try {
      if (link == null) {
        navigator.push(MaterialPageRoute<void>(
          builder: (_) => _UnavailableScreen(item: item),
        ));
        return;
      }
      if (link.kind == DeepLinkKind.watch) {
        final episode = await api.fetchEpisode(link.id);
        if (!mounted) return;
        if (episode == null) {
          navigator.push(MaterialPageRoute<void>(
            builder: (_) => _UnavailableScreen(item: item),
          ));
          return;
        }
        navigator.push(MaterialPageRoute<void>(
          builder: (_) => WatchScreen(episode: episode, playlist: <Episode>[episode]),
        ));
      } else {
        final detail = await api.fetchSeriesDetail(link.id);
        if (!mounted) return;
        final series = detail.series;
        if (series == null) {
          navigator.push(MaterialPageRoute<void>(
            builder: (_) => _UnavailableScreen(item: item),
          ));
          return;
        }
        navigator.push(MaterialPageRoute<void>(
          builder: (_) => SeriesScreen(series: series),
        ));
      }
    } on ApiException {
      if (!mounted) return;
      navigator.push(MaterialPageRoute<void>(
        builder: (_) => _UnavailableScreen(item: item),
      ));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.get('notifications_title')),
        actions: <Widget>[
          if (_unread > 0)
            TextButton(
              onPressed: _markAllRead,
              child: Text(l10n.get('notifications_mark_all')),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.cloud_off_rounded, size: 44, color: scheme.onSurface.withValues(alpha: 0.4)),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        TextButton(onPressed: _reload, child: Text(l10n.get('retry'))),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _reload,
                  child: ListView(
                    controller: _scroll,
                    children: [
                      if (_muted) _MutedBanner(text: l10n.get('notifications_muted')),
                      if (_items.isEmpty && !_muted)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 64, 24, 24),
                          child: Column(
                            children: [
                              Icon(Icons.notifications_none_rounded,
                                  size: 48, color: scheme.onSurface.withValues(alpha: 0.4)),
                              const SizedBox(height: 12),
                              Text(l10n.get('notifications_empty'), textAlign: TextAlign.center),
                            ],
                          ),
                        ),
                      ..._items.map((item) => _NotificationTile(
                            item: item,
                            onTap: () => _open(item),
                          )),
                      if (_loadingMore)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                    ],
                  ),
                ),
    );
  }
}

class _MutedBanner extends StatelessWidget {
  const _MutedBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.notifications_off_outlined, color: scheme.onSurface.withValues(alpha: 0.7)),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item, required this.onTap});

  final AppNotification item;
  final VoidCallback onTap;

  IconData get _icon {
    switch (item.type) {
      case 'episode':
      case 'new_episode':
        return Icons.play_circle_outline_rounded;
      case 'series':
        return Icons.movie_outlined;
      case 'ticket':
      case 'ticket_reply':
        return Icons.support_agent_rounded;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: scheme.surfaceContainerHighest,
        child: Icon(_icon, color: scheme.primary),
      ),
      title: Text(
        item.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: item.isRead ? FontWeight.w400 : FontWeight.w700,
        ),
      ),
      subtitle: item.message.isEmpty
          ? null
          : Text(item.message, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (item.createdAt != null)
            Text(
              _shortWhen(item.createdAt!),
              style: TextStyle(fontSize: 11, color: scheme.onSurface.withValues(alpha: 0.6)),
            ),
          if (!item.isRead)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: scheme.primary, shape: BoxShape.circle),
              ),
            ),
        ],
      ),
    );
  }

  static String _shortWhen(DateTime when) {
    final delta = DateTime.now().difference(when);
    if (delta.inMinutes < 60) return '${delta.inMinutes.clamp(1, 59)}m';
    if (delta.inHours < 24) return '${delta.inHours}h';
    if (delta.inDays < 30) return '${delta.inDays}d';
    return '${when.year}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}';
  }
}

/// Where a tap lands when the link cannot take it anywhere: the notification's
/// own words, plus the site page when the item carries one.
class _UnavailableScreen extends StatelessWidget {
  const _UnavailableScreen({required this.item});

  final AppNotification item;

  bool get _hasSiteLink =>
      (item.link ?? '').startsWith('http://') || (item.link ?? '').startsWith('https://');

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.get('notifications_title'))),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Icon(Icons.info_outline_rounded, size: 44, color: scheme.onSurface.withValues(alpha: 0.4)),
          const SizedBox(height: 16),
          Text(item.title, style: Theme.of(context).textTheme.titleLarge),
          if (item.message.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(item.message),
          ],
          const SizedBox(height: 24),
          Text(
            l10n.get('notifications_unavailable'),
            style: TextStyle(color: scheme.onSurface.withValues(alpha: 0.7)),
          ),
          const SizedBox(height: 24),
          if (_hasSiteLink)
            FilledButton(
              onPressed: () => launchUrl(Uri.parse(item.link!), mode: LaunchMode.externalApplication),
              child: Text(l10n.get('notifications_open_site')),
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.get('notifications_back')),
          ),
        ],
      ),
    );
  }
}
