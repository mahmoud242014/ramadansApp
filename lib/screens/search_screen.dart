import 'dart:async';

import 'package:flutter/material.dart';

import '../app.dart';
import '../config.dart';
import '../models.dart';
import '../widgets/poster_card.dart';
import '../widgets/state_views.dart';
import 'series_screen.dart';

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
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              controller: _controller,
              autofocus: false,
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
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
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

  Widget _body(dynamic l10n) {
    if (_error != null) {
      return Center(
        child: SingleChildScrollView(
          child: ErrorView(message: _error!, onRetry: () => _submit(_submitted)),
        ),
      );
    }
    if (_searched) {
      if (_results.isEmpty) {
        return Center(child: EmptyView(message: l10n.get('search_empty') as String));
      }
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 160,
          childAspectRatio: 0.52,
          crossAxisSpacing: 12,
          mainAxisSpacing: 16,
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
    }
    if (_suggestions.isNotEmpty) {
      return ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: _suggestions.length,
        separatorBuilder: (context, index) => const Divider(height: 1, indent: 16, endIndent: 16),
        itemBuilder: (context, index) {
          final item = _suggestions[index];
          return ListTile(
            leading: SizedBox(
              width: 40,
              height: 56,
              child: PosterCard.forSearch(item, width: 40),
            ),
            title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              item.category,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.north_east_rounded, size: 18),
            onTap: () => _openSeries(item.toSeries()),
          );
        },
      );
    }
    return Center(child: EmptyView(message: l10n.get('search_start') as String, icon: Icons.search_rounded));
  }
}
