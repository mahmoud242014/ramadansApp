import 'package:flutter/material.dart';

import '../app.dart';
import '../l10n/l10n.dart';
import '../models.dart';
import '../widgets/ad_banner.dart';
import '../widgets/app_image.dart';
import '../widgets/poster_card.dart';
import '../widgets/section_header.dart';
import '../widgets/state_views.dart';
import 'browse_screen.dart';
import 'latest_screen.dart';
import 'search_screen.dart';
import 'series_screen.dart';
import 'watch_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<HomeData>? _future;
  final PageController _pageController = PageController(viewportFraction: 0.88);
  int _page = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= AppScope.apiOf(context).fetchHome();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final api = AppScope.apiOf(context);
    final future = api.fetchHome();
    setState(() => _future = future);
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

  void _openBrowse({String? category}) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BrowseScreen(initialCategory: category),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Text(
              l10n.appName,
              style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5),
            ),
            const SizedBox(width: 6),
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: scheme.secondary, shape: BoxShape.circle),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l10n.get('search_title'),
            icon: const Icon(Icons.search_rounded),
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const SearchScreen(),
              ));
            },
          ),
        ],
      ),
      body: FutureBuilder<HomeData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView(height: 420);
          }
          if (snapshot.hasError) {
            return Center(
              child: SingleChildScrollView(
                child: ErrorView(message: '${snapshot.error}', onRetry: _reload),
              ),
            );
          }
          final data = snapshot.data;
          if (data == null) {
            return Center(child: EmptyView(message: l10n.get('empty_default')));
          }
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                if (data.featured.isNotEmpty) ...[
                  SectionHeader(title: l10n.get('home_featured')),
                  SizedBox(
                    height: 208,
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: data.featured.length,
                      onPageChanged: (value) => setState(() => _page = value),
                      itemBuilder: (context, index) {
                        final series = data.featured[index];
                        return _FeaturedCard(series: series, onTap: () => _openSeries(series));
                      },
                    ),
                  ),
                  if (data.featured.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List<Widget>.generate(data.featured.length, (index) {
                          final active = index == _page;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: active ? 16 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: active ? scheme.secondary : scheme.onSurface.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          );
                        }),
                      ),
                    ),
                ],
                if (data.spotlight.isNotEmpty) ...[
                  SectionHeader(
                    title: l10n.get('home_spotlight'),
                    onSeeAll: () => _openBrowse(),
                    seeAllLabel: l10n.get('see_all'),
                  ),
                  SizedBox(
                    height: 218,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: data.spotlight.length,
                      separatorBuilder: (context, index) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final series = data.spotlight[index];
                        return PosterCard.forSeries(series, onTap: () => _openSeries(series));
                      },
                    ),
                  ),
                ],
                SectionHeader(title: l10n.get('home_categories')),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: data.categoryNames
                        .map((name) => ActionChip(
                              label: Text(name),
                              onPressed: () => _openBrowse(category: name),
                            ))
                        .toList(),
                  ),
                ),
                if (data.latestEpisodes.isNotEmpty) ...[
                  SectionHeader(
                    title: l10n.get('home_latest'),
                    onSeeAll: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => const LatestScreen(),
                    )),
                    seeAllLabel: l10n.get('see_all'),
                  ),
                  SizedBox(
                    height: 132,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: data.latestEpisodes.length,
                      separatorBuilder: (context, index) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final episode = data.latestEpisodes[index];
                        return _EpisodeCard(
                          episode: episode,
                          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => WatchScreen(
                              episode: episode,
                              playlist: data.latestEpisodes,
                            ),
                          )),
                        );
                      },
                    ),
                  ),
                ],
                const AdBanner(),
                if (data.series.isNotEmpty) ...[
                  SectionHeader(
                    title: l10n.get('home_series'),
                    onSeeAll: () => _openBrowse(),
                    seeAllLabel: l10n.get('see_all'),
                  ),
                  SizedBox(
                    height: 218,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: data.series.length,
                      separatorBuilder: (context, index) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final series = data.series[index];
                        return PosterCard.forSeries(series, onTap: () => _openSeries(series));
                      },
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({required this.series, required this.onTap});

  final Series series;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            fit: StackFit.expand,
            children: [
              AppImage(url: series.imageUrl),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.black.withValues(alpha: 0.05),
                      Colors.black.withValues(alpha: 0.82),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 14,
                right: 14,
                bottom: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      series.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (series.hasRating) ...[
                          const Icon(Icons.star_rounded, size: 15, color: Color(0xFFFFD700)),
                          const SizedBox(width: 3),
                          Text(
                            series.ratingLabel,
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Text(
                            series.category,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ),
                        Text(
                          L10n.views(series.views),
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EpisodeCard extends StatelessWidget {
  const _EpisodeCard({required this.episode, required this.onTap});

  final Episode episode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppScope.l10nOf(context);
    return SizedBox(
      width: 172,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 97,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AppImage(url: episode.thumbnail, radius: BorderRadius.circular(10)),
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: Colors.black.withValues(alpha: 0.2),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(Icons.play_circle_fill_rounded, size: 34, color: Colors.white70),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              episode.seriesTitle.trim().isNotEmpty ? episode.seriesTitle : episode.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            Text(
              '${l10n.get('series_episode')} ${episode.episodeNumber}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
