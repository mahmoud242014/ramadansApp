import 'package:flutter/material.dart';

import '../app.dart';
import '../data/watch_history.dart';
import '../l10n/l10n.dart';
import '../models.dart';
import '../theme/brand.dart';
import '../widgets/ad_banner.dart';
import '../widgets/hero_banner.dart';
import '../widgets/rails.dart';
import '../widgets/state_views.dart';
import 'browse_screen.dart';
import 'latest_screen.dart';
import 'search_screen.dart';
import 'series_screen.dart';
import 'settings_screen.dart';
import 'watch_screen.dart';

/// The browsing front page: a hero for the featured title, then rails built
/// from the payload's own fields.
///
/// Every rail comes from something the site actually returns: the featured
/// list, the category each series carries, the latest episodes, and views.
/// Nothing is invented to fill a row.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _Rail {
  const _Rail(this.title, this.items);

  final String title;
  final List<Series> items;
}

class _HomeScreenState extends State<HomeScreen> {
  Future<HomeData>? _future;
  WatchLedger _ledger = WatchLedger.empty;
  List<HistoryEntry> _recent = const <HistoryEntry>[];
  final PageController _pages = PageController();
  int _page = 0;
  int? _opening;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_future == null) {
      _future = AppScope.apiOf(context).fetchHome();
      _loadHistory();
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Progress comes from the site when there is a session, and from this
  /// device's cache when there is not. The service decides; nothing here can
  /// fail because of it.
  Future<void> _loadHistory() async {
    final service = AppScope.historyOf(context);
    await service.load();
    if (!mounted) return;
    setState(() {
      _ledger = service.ledger;
      _recent = service.recent;
    });
  }

  Future<void> _reload() async {
    final api = AppScope.apiOf(context);
    final future = api.fetchHome();
    setState(() => _future = future);
    await _loadHistory();
    try {
      await future;
    } catch (_) {
      // The FutureBuilder renders the error.
    }
  }

  void _openSeries(Series series) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SeriesScreen(series: series),
    ));
  }

  /// Play on the hero opens what the detail screen would resume: the latest
  /// episode this device has a position for, else the first one.
  Future<void> _playFeatured(Series series) async {
    if (_opening != null) return;
    final api = AppScope.apiOf(context);
    final l10n = AppScope.l10nOf(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _opening = series.id);
    try {
      final detail = await api.fetchSeriesDetail(series.id);
      if (!mounted) return;
      final target = _ledger.resumeTarget(detail.episodes);
      if (target == null) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.get('series_no_episodes'))));
        return;
      }
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => WatchScreen(episode: target, playlist: detail.episodes),
      ));
      if (mounted) await _loadHistory();
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('$error')));
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  void _openEpisode(Episode episode, List<Episode> playlist) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(
          builder: (_) => WatchScreen(episode: episode, playlist: playlist),
        ))
        .then((_) {
      if (mounted) _loadHistory();
    });
  }

  void _openSearch() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const SearchScreen(),
    ));
  }

  void _openSettings() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const SettingsScreen(),
    ));
  }

  void _openBrowse({String? category}) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BrowseScreen(initialCategory: category),
    ));
  }

  /// One rail per real category the series carry, plus the most watched. A
  /// category needs at least three titles before it is worth a row.
  List<_Rail> _rails(HomeData data, L10n l10n) {
    final rails = <_Rail>[];
    final top = List<Series>.from(data.series)
      ..sort((a, b) => b.views.compareTo(a.views));
    if (top.isNotEmpty) {
      rails.add(_Rail(l10n.get('home_top'), top.take(12).toList()));
    }
    final grouped = <String, List<Series>>{};
    for (final series in data.series) {
      final name = series.category.trim();
      if (name.isEmpty) continue;
      grouped.putIfAbsent(name, () => <Series>[]).add(series);
    }
    for (final name in data.categoryNames) {
      final items = grouped.remove(name);
      if (items != null && items.length >= 3) rails.add(_Rail(name, items));
    }
    for (final entry in grouped.entries) {
      if (entry.value.length >= 3) rails.add(_Rail(entry.key, entry.value));
    }
    return rails;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 900;
    final heroHeight = wide ? 400.0 : (size.height * 0.58).clamp(340.0, 520.0);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 20,
        title: const _Wordmark(),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.get('search_title'),
            icon: const Icon(Icons.search_rounded, color: Colors.white),
            onPressed: _openSearch,
          ),
          IconButton(
            tooltip: l10n.get('nav_settings'),
            icon: const Icon(Icons.settings_outlined, color: Colors.white),
            onPressed: _openSettings,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: FutureBuilder<HomeData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView(height: 420);
          }
          if (snapshot.hasError) {
            return SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  child: ErrorView(message: '${snapshot.error}', onRetry: _reload),
                ),
              ),
            );
          }
          final data = snapshot.data;
          if (data == null) {
            return Center(child: EmptyView(message: l10n.get('empty_default')));
          }
          final heroes = data.featured.isNotEmpty
              ? data.featured
              : (List<Series>.from(data.series)
                    ..sort((a, b) => b.views.compareTo(a.views)))
                  .take(3)
                  .toList();
          final rails = _rails(data, l10n);
          final continueEpisodes =
              _recent.map((entry) => entry.toEpisode()).toList();
          return RefreshIndicator(
            onRefresh: _reload,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: <Widget>[
                if (heroes.isNotEmpty)
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: heroHeight,
                      child: PageView.builder(
                        controller: _pages,
                        itemCount: heroes.length,
                        onPageChanged: (value) => setState(() => _page = value),
                        itemBuilder: (context, index) {
                          final series = heroes[index];
                          return HeroBanner(
                            series: series,
                            busy: _opening == series.id,
                            onPlay: () => _playFeatured(series),
                            onOpen: () => _openSeries(series),
                          );
                        },
                      ),
                    ),
                  ),
                if (heroes.length > 1)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 2),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List<Widget>.generate(heroes.length, (index) {
                          final active = index == _page;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: active ? 18 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: active
                                  ? Brand.gold
                                  : Colors.white.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                if (continueEpisodes.isNotEmpty)
                  SliverToBoxAdapter(
                    child: EpisodeRail(
                      title: l10n.get('home_continue'),
                      episodes: continueEpisodes,
                      progress: _ledger,
                      onTap: (episode) => _openEpisode(episode, continueEpisodes),
                    ),
                  ),
                for (final rail in rails)
                  SliverToBoxAdapter(
                    child: PosterRail(
                      title: rail.title,
                      items: rail.items,
                      onTap: _openSeries,
                      onSeeAll: () => _openBrowse(),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: EpisodeRail(
                    title: l10n.get('home_latest'),
                    episodes: data.latestEpisodes,
                    progress: _ledger,
                    onTap: (episode) => _openEpisode(episode, data.latestEpisodes),
                    onSeeAll: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const LatestScreen()),
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: AdBanner()),
                SliverToBoxAdapter(
                  child: PosterRail(
                    title: l10n.get('home_series'),
                    items: data.series,
                    onTap: _openSeries,
                    onSeeAll: () => _openBrowse(),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 28)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: const <Widget>[
        Icon(Icons.nightlight_round, size: 17, color: Brand.gold),
        SizedBox(width: 6),
        Text(
          'RAMADANS.SITE',
          style: TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.1,
            shadows: <Shadow>[Shadow(blurRadius: 10, color: Colors.black54)],
          ),
        ),
      ],
    );
  }
}
