import 'dart:async';

import 'package:flutter/material.dart';

import '../app.dart';
import '../config.dart';
import '../l10n/l10n.dart';
import '../models.dart';
import '../widgets/poster_card.dart';
import '../widgets/state_views.dart';
import 'series_screen.dart';

/// Search: a field, live suggestions while typing, and a poster grid for the
/// results.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  List<SearchResultItem> _suggestions = <SearchResultItem>[];
  List<SearchResultItem> _results = <SearchResultItem>[];
  bool _searching = false;
  bool _searched = false;
  String _submitted = '';
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String raw) {
    _debounce?.cancel();
    final query = raw.trim();
    setState(() {});
    if (query.length < 2) {
      setState(() {
        _suggestions = <SearchResultItem>[];
        _results = <SearchResultItem>[];
        _searched = false;
        _error = null;
      });
      return;
    }
    _debounce = Timer(AppConfig.searchDebounce, () => _loadSuggestions(query));
  }

  Future<void> _loadSuggestions(String query) async {
    if (!mounted) return;
    final api = AppScope.apiOf(context);
    try {
      final items = await api.suggest(query);
      if (!mounted || _controller.text.trim() != query) return;
      setState(() => _suggestions = items);
    } catch (_) {
      if (!mounted) return;
      setState(() => _suggestions = <SearchResultItem>[]);
    }
  }

  Future<void> _submit(String raw) async {
    final query = raw.trim();
    if (query.length < 2) return;
    if (!mounted) return;
    final api = AppScope.apiOf(context);
    _debounce?.cancel();
    setState(() {
      _searching = true;
      _searched = true;
      _submitted = query;
      _error = null;
    });
    try {
      final items = await api.search(query);
      if (!mounted) return;
      setState(() {
        _results = items;
        _suggestions = <SearchResultItem>[];
        _searching = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _searching = false;
      });
    }
  }

  void _openSeries(Series series) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SeriesScreen(series: series),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.get('search_title'))),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              onSubmitted: _submit,
              decoration: InputDecoration(
                hintText: l10n.get('search_hint'),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _controller.clear();
                          _onChanged('');
                        },
                      ),
                filled: true,
                fillColor: scheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: scheme.primary.withValues(alpha: 0.6)),
                ),
              ),
            ),
          ),
          if (_searching) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: _body(l10n)),
        ],
      ),
    );
  }

  Widget _body(L10n l10n) {
    if (_error != null) {
      return Center(
        child: SingleChildScrollView(
          child: ErrorView(message: _error!, onRetry: () => _submit(_submitted)),
        ),
      );
    }
    if (_searched) {
      if (_results.isEmpty) {
        return Center(child: EmptyView(message: l10n.get('search_empty')));
      }
      return LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 1200
              ? 8
              : constraints.maxWidth >= 900
                  ? 6
                  : constraints.maxWidth >= 600
                      ? 4
                      : 3;
          const spacing = 10.0;
          final usable = constraints.maxWidth - 40 - spacing * (columns - 1);
          final cellWidth = usable / columns;
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: spacing,
              mainAxisSpacing: 18,
              mainAxisExtent: cellWidth * 1.5 + 26,
            ),
            itemCount: _results.length,
            itemBuilder: (context, index) {
              final item = _results[index];
              return PosterCard.forSearch(
                item,
                width: double.infinity,
                onTap: () => _openSeries(item.toSeries()),
              );
            },
          );
        },
      );
    }
    if (_suggestions.isNotEmpty) {
      return ListView.separated(
        padding: const EdgeInsets.only(bottom: 20),
        itemCount: _suggestions.length,
        separatorBuilder: (context, index) =>
            const Divider(height: 1, indent: 20, endIndent: 20),
        itemBuilder: (context, index) {
          final item = _suggestions[index];
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                width: 42,
                height: 63,
                child: PosterCard.forSearch(
                  item,
                  width: 42,
                  showTitle: false,
                ),
              ),
            ),
            title: Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: item.category.trim().isEmpty
                ? null
                : Text(
                    item.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
            trailing: const Icon(Icons.north_west_rounded, size: 18),
            onTap: () => _openSeries(item.toSeries()),
          );
        },
      );
    }
    return Center(
      child: EmptyView(message: l10n.get('search_start'), icon: Icons.search_rounded),
    );
  }
}
