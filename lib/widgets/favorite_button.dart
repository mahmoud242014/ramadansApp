import 'package:flutter/material.dart';

import '../app.dart';
import '../data/api_client.dart';
import '../screens/auth/auth_flow_screen.dart';
import '../theme/brand.dart';

/// The heart on a series screen. Reads the saved list once to learn the current
/// state, then adds or removes the series.
///
/// Signed out, it opens the sign-in screen instead of failing quietly.
class FavoriteButton extends StatefulWidget {
  const FavoriteButton({super.key, required this.seriesId, this.color, this.label});

  final int seriesId;
  final Color? color;

  /// When set, the button draws as a labelled pill instead of a bare icon.
  final String? label;

  @override
  State<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<FavoriteButton> {
  bool _saved = false;
  bool _known = false;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_known && !_busy) _load();
  }

  Future<void> _load() async {
    final auth = AppScope.of(context).auth;
    final token = auth.session.value?.token;
    if (token == null) {
      _known = true;
      return;
    }
    _busy = true;
    try {
      final page = await AppScope.of(context).api.fetchFavorites(token: token);
      if (!mounted) return;
      setState(() {
        _saved = page.items.any((item) => item.seriesId == widget.seriesId);
        _known = true;
      });
    } on ApiException {
      // Leave the heart in its unknown state; tapping will try again.
    } finally {
      _busy = false;
    }
  }

  Future<void> _toggle() async {
    final auth = AppScope.of(context).auth;
    final api = AppScope.of(context).api;
    final messenger = ScaffoldMessenger.of(context);
    final token = auth.session.value?.token;
    if (token == null) {
      final signedIn = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const AuthFlowScreen()),
      );
      if (signedIn == true) _load();
      return;
    }
    setState(() => _busy = true);
    try {
      if (_saved) {
        await api.removeFavorite(token: token, seriesId: widget.seriesId);
      } else {
        await api.addFavorite(token: token, seriesId: widget.seriesId);
      }
      if (!mounted) return;
      setState(() {
        _saved = !_saved;
        _known = true;
      });
      messenger.showSnackBar(
        SnackBar(content: Text(_saved ? 'Saved to your list' : 'Removed from your list')),
      );
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.onSurface;
    final icon = Icon(
      _saved ? Icons.favorite_rounded : Icons.add_rounded,
      color: color,
    );
    final label = widget.label;
    if (label != null) {
      return OutlinedButton.icon(
        onPressed: _busy ? null : _toggle,
        icon: icon,
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          side: BorderSide(color: color.withValues(alpha: 0.35)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(
            fontFamily: Brand.fontFamily,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      );
    }
    return IconButton(
      tooltip: _saved ? 'Remove from your list' : 'Save to your list',
      onPressed: _busy ? null : _toggle,
      icon: icon,
    );
  }
}
