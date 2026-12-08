import 'package:flutter/material.dart';

import '../app.dart';
import '../models.dart';
import '../widgets/poster_card.dart';
import '../widgets/state_views.dart';
import 'series_screen.dart';

enum SeriesSort { defaultOrder, views, rating, newest, title }

/// Browse reads the whole catalogue from /api/app/series.php a page at a time,
/// so it is not limited to the 30 series app-home carries.
class BrowseScreen extends StatefulWidget {
  const BrowseScreen({super.key, this.initialCategory});

  final String? initialCategory;

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  static const int _perPage = 24;

  final ScrollController _scroll = ScrollController();
  final List<Series> _items = <Series>[];
  List<Category> _categories = const <Category>[];
  String? _category;
  SeriesSort _sort = SeriesSort.defaultOrder;
  int _page = 0;
  int _total = 0;
  bool _loading = false;
  bool _loadingMore = false;
  bool _reachedEnd = false;
  String? _error;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
    _scroll.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _loadCategories();
    _loadFirstPage();
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  /// The site sorts by views, rating and newest itself. Title is sorted on the
  /// pages already loaded, so the menu still means something.
  String? get _serverSort {
    switch (_sort) {
      case SeriesSort.views:
        return 'views';
      case SeriesSort.rating:
        return 'rating';
      case SeriesSort.newest:
        return 'newest';
      case SeriesSort.title:
      case SeriesSort.defaultOrder:
        return null;
    }
  }

  List<Series> get _visible {
    if (_sort != SeriesSort.title) return _items;
    return List<Series>.from(_items)..sort((a, b) => a.title.compareTo(b.title));
  }

  Future<void> _loadCategories() async {
    final api = AppScope.apiOf(context);
    try {
      final home = await api.fetchHome();
      if (!mounted) return;
      setState(() => _categories = home.categories);
    } catch (_) {
      // The chips stay empty; the catalogue still works without them.
    }
  }

  Future<void> _loadFirstPage() async {
    final api = AppScope.apiOf(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await api.fetchCatalogue(
        category: _category,
        sort: _serverSort,
        page: 1,
        perPage: _perPage,
      );
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _page = page.page;
        _total = page.total;
        _reachedEnd = !page.hasMore || page.items.isEmpty;
        _loading = false;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || _reachedEnd) return;
    final api = AppScope.apiOf(context);
    setState(() => _loadingMore = true);
    try {
      final next = await api.fetchCatalogue(
        category: _category,
        sort: _serverSort,
        page: _page + 1,
        perPage: _perPage,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(next.items);
        _page = next.page;
        _total = next.total;
        _reachedEnd = !next.hasMore || next.items.isEmpty;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        _reachedEnd = true;
      });
    }
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 600) {
      _loadMore();
    }
  }

  void _selectCategory(String? name) {
    if (name == _category) return;
    setState(() => _category = name);
    _loadFirstPage();
  }

  void _selectSort(SeriesSort value) {
    if (value == _sort) return;
    setState(() => _sort = value);
    _loadFirstPage();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final items = _visible;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.get('browse_title')),
        actions: [
          PopupMenuButton<SeriesSort>(
            icon: const Icon(Icons.sort_rounded),
            tooltip: l10n.get('browse_sort'),
            initialValue: _sort,
            onSelected: _selectSort,
            itemBuilder: (context) => <PopupMenuEntry<SeriesSort>>[
              PopupMenuItem<SeriesSort>(
                value: SeriesSort.defaultOrder,
                child: Text(l10n.get('sort_default')),
              ),
              PopupMenuItem<SeriesSort>(
                value: SeriesSort.views,
                child: Text(l10n.get('sort_views')),
              ),
              PopupMenuItem<SeriesSort>(
                value: SeriesSort.rating,
                child: Text(l10n.get('sort_rating')),
              ),
              PopupMenuItem<SeriesSort>(
                value: SeriesSort.newest,
                child: Text(l10n.get('sort_newest')),
              ),
              PopupMenuItem<SeriesSort>(
                value: SeriesSort.title,
                child: Text(l10n.get('sort_title')),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: _categories.length + 1,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final name = index == 0 ? null : _categories[index - 1].name;
                final selected = name == _category;
                return ChoiceChip(
                  label: Text(name ?? l10n.get('browse_all')),
                  selected: selected,
                  onSelected: (_) => _selectCategory(name),
                  selectedColor: scheme.primary.withValues(alpha: 0.85),
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : scheme.onSurface,
                    fontSize: 12,
                  ),
                );
              },
            ),
          ),
          Expanded(child: _body(context, items)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, List<Series> items) {
    if (_loading) return const LoadingView(height: 420);
    if (_error != null && _items.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: ErrorView(message: _error!, onRetry: _loadFirstPage),
        ),
      );
    }
    if (items.isEmpty) return Center(child: EmptyView());
    return CustomScrollView(
      controller: _scroll,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 160,
              childAspectRatio: 0.52,
              crossAxisSpacing: 12,
              mainAxisSpacing: 16,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final series = items[index];
                return PosterCard.forSeries(
                  series,
                  width: double.infinity,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => SeriesScreen(series: series)),
                  ),
                );
              },
              childCount: items.length,
            ),
          ),
        ),
        SliverToBoxAdapter(child: _footer(context, items.length)),
      ],
    );
  }

  Widget _footer(BuildContext context, int shown) {
    final muted = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.45);
    if (_loadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      );
    }
    if (_reachedEnd && _total > 0) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        child: Center(
          child: Text('$shown / $_total', style: TextStyle(color: muted, fontSize: 12)),
        ),
      );
    }
    return const SizedBox(height: 28);
  }
}
