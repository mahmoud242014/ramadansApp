import 'package:flutter/material.dart';

import '../app.dart';
import '../models.dart';
import '../widgets/poster_card.dart';
import '../widgets/state_views.dart';
import 'series_screen.dart';

enum SeriesSort { defaultOrder, views, rating, newest, title }

class BrowseScreen extends StatefulWidget {
  const BrowseScreen({super.key, this.initialCategory});

  final String? initialCategory;

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  Future<HomeData>? _future;
  String? _category;
  SeriesSort _sort = SeriesSort.defaultOrder;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future ??= AppScope.apiOf(context).fetchHome();
  }

  Future<void> _reload() async {
    final api = AppScope.apiOf(context);
    final future = api.fetchHome();
    setState(() => _future = future);
    try {
      await future;
    } catch (_) {}
  }

  List<Series> _apply(List<Series> input) {
    final filtered = _category == null
        ? List<Series>.from(input)
        : input.where((item) => item.category == _category).toList();
    switch (_sort) {
      case SeriesSort.views:
        filtered.sort((a, b) => b.views.compareTo(a.views));
        break;
      case SeriesSort.rating:
        filtered.sort((a, b) => b.rating.compareTo(a.rating));
        break;
      case SeriesSort.newest:
        filtered.sort((a, b) => b.id.compareTo(a.id));
        break;
      case SeriesSort.title:
        filtered.sort((a, b) => a.title.compareTo(b.title));
        break;
      case SeriesSort.defaultOrder:
        break;
    }
    return filtered;
  }

  String _sortLabel(String code, String key) => AppScope.l10nOf(context).get(key);

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.get('browse_title')),
        actions: [
          PopupMenuButton<SeriesSort>(
            icon: const Icon(Icons.sort_rounded),
            tooltip: l10n.get('browse_sort'),
            initialValue: _sort,
            onSelected: (value) => setState(() => _sort = value),
            itemBuilder: (context) => <PopupMenuEntry<SeriesSort>>[
              PopupMenuItem<SeriesSort>(
                value: SeriesSort.defaultOrder,
                child: Text(_sortLabel('default', 'sort_default')),
              ),
              PopupMenuItem<SeriesSort>(
                value: SeriesSort.views,
                child: Text(_sortLabel('views', 'sort_views')),
              ),
              PopupMenuItem<SeriesSort>(
                value: SeriesSort.rating,
                child: Text(_sortLabel('rating', 'sort_rating')),
              ),
              PopupMenuItem<SeriesSort>(
                value: SeriesSort.newest,
                child: Text(_sortLabel('newest', 'sort_newest')),
              ),
              PopupMenuItem<SeriesSort>(
                value: SeriesSort.title,
                child: Text(_sortLabel('title', 'sort_title')),
              ),
            ],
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
          if (data == null) return Center(child: EmptyView());

          final categories = <String?>[null, ...data.categoryNames];
          final items = _apply(data.series);
          return Column(
            children: [
              SizedBox(
                height: 52,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: categories.length,
                  separatorBuilder: (context, index) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final name = categories[index];
                    final selected = name == _category;
                    return ChoiceChip(
                      label: Text(name ?? l10n.get('browse_all')),
                      selected: selected,
                      onSelected: (_) => setState(() => _category = name),
                      selectedColor: scheme.primary.withValues(alpha: 0.85),
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : scheme.onSurface,
                        fontSize: 12,
                      ),
                    );
                  },
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? Center(child: EmptyView())
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 160,
                          childAspectRatio: 0.52,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 16,
                        ),
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final series = items[index];
                          return PosterCard.forSeries(
                            series,
                            width: double.infinity,
                            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                              builder: (_) => SeriesScreen(series: series),
                            )),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
