import 'package:flutter/material.dart';

import '../app.dart';
import '../data/api_client.dart';
import '../models.dart';
import 'app_image.dart';
import 'state_views.dart';

/// Comments for a series or an episode.
///
/// Reading is public on the site, so this works signed out. Posting needs a
/// session, which is why a 401 here is shown as "sign in to comment" rather
/// than as an error.
class CommentsSection extends StatefulWidget {
  const CommentsSection({super.key, required this.seriesId, this.episodeId});

  final int seriesId;
  final int? episodeId;

  @override
  State<CommentsSection> createState() => _CommentsSectionState();
}

class _CommentsSectionState extends State<CommentsSection> {
  final List<Comment> _comments = <Comment>[];
  int _page = 0;
  int _total = 0;
  int? _nextAfterId;
  bool _loading = true;
  bool _loadingMore = false;
  bool _needsSignIn = false;
  bool _hidden = false;
  String? _error;
  bool _started = false;
  bool _posting = false;
  final TextEditingController _draft = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  /// Posting needs a session; reading does not.
  Future<void> _post() async {
    final text = _draft.text.trim();
    final token = AppScope.of(context).auth.session.value?.token;
    if (text.isEmpty || token == null || _posting) return;
    setState(() => _posting = true);
    final api = AppScope.apiOf(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final created = await api.postComment(
        token: token,
        text: text,
        seriesId: widget.episodeId == null ? widget.seriesId : null,
        episodeId: widget.episodeId,
      );
      if (!mounted) return;
      setState(() {
        _comments.insert(0, created);
        _total += 1;
        _posting = false;
        _draft.clear();
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _posting = false);
      messenger?.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _delete(Comment comment) async {
    final token = AppScope.of(context).auth.session.value?.token;
    if (token == null) return;
    final api = AppScope.apiOf(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await api.deleteComment(token: token, id: comment.id);
      if (!mounted) return;
      setState(() {
        _comments.removeWhere((item) => item.id == comment.id);
        if (_total > 0) _total -= 1;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      messenger?.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _load({bool more = false}) async {
    final api = AppScope.apiOf(context);
    final auth = AppScope.of(context).auth;
    setState(() {
      if (more) {
        _loadingMore = true;
      } else {
        _loading = true;
        _error = null;
        _needsSignIn = false;
      }
    });
    try {
      final page = await api.fetchComments(
        seriesId: widget.episodeId == null ? widget.seriesId : null,
        episodeId: widget.episodeId,
        page: more ? _page + 1 : 1,
        afterId: more ? _nextAfterId : null,
        token: auth.session.value?.token,
      );
      if (!mounted) return;
      setState(() {
        if (!more) _comments.clear();
        _comments.addAll(page.comments);
        _page = page.page;
        _total = page.total;
        _hidden = page.hidden;
        _nextAfterId = page.nextAfterId;
        _loading = false;
        _loadingMore = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (error.statusCode == 401) {
          _needsSignIn = true;
        } else {
          _error = error.message;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = '$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                l10n.get('comments_title'),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (_total > 0) ...[
                const SizedBox(width: 8),
                Text(
                  '$_total',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: scheme.onSurface.withValues(alpha: 0.5)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          if (_loading)
            const LoadingView(height: 90)
          else if (_needsSignIn)
            _Note(text: l10n.get('comments_signin'))
          else if (_hidden)
            _Note(text: l10n.get('comments_hidden'))
          else if (_error != null)
            ErrorView(message: _error!, onRetry: () => _load())
          else if (_comments.isEmpty)
            _Note(text: l10n.get('comments_empty'))
          else ...[
            for (final comment in _comments)
              _CommentTile(
                comment: comment,
                onDelete: comment.isMine ? () => _delete(comment) : null,
              ),
            if (_nextAfterId != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: TextButton(
                  onPressed: _loadingMore ? null : () => _load(more: true),
                  child: Text(l10n.get('comments_more')),
                ),
              ),
          ],
          if (_canWrite(context)) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _draft,
                    maxLength: 1000,
                    minLines: 1,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: l10n.get('comments_hint'),
                      counterText: '',
                      isDense: true,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _posting ? null : _post,
                  icon: const Icon(Icons.send_rounded, size: 20),
                  tooltip: l10n.get('comments_post'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  bool _canWrite(BuildContext context) {
    final auth = AppScope.of(context).auth;
    return auth.isAvailable && auth.session.value?.token != null;
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        text,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment, this.onDelete});

  final Comment comment;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppScope.l10nOf(context);
    final when = comment.createdAt;
    // A comment waiting for moderation is dimmed and labelled, so nobody takes
    // it for something other visitors can already see.
    return Opacity(
      opacity: comment.pending ? 0.6 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (comment.avatarUrl.isNotEmpty) ...[
                  ClipOval(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: AppImage(url: comment.avatarUrl),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    comment.author.isEmpty ? '?' : comment.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
                if (comment.pending)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Text(
                      l10n.get('comments_pending'),
                      style: TextStyle(fontSize: 10, color: scheme.secondary),
                    ),
                  ),
                if (when != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Text(
                      '${when.year}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurface.withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                if (onDelete != null)
                  InkWell(
                    onTap: onDelete,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        size: 16,
                        color: scheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(comment.body, style: const TextStyle(height: 1.4)),
          ],
        ),
      ),
    );
  }
}
