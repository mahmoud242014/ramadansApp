import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:floating/floating.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../app.dart';
import '../l10n/l10n.dart';
import '../models.dart';
import '../playback/playback_service.dart';
import '../widgets/app_image.dart';

/// The player screen: a view over [PlaybackService], which owns the stream.
///
/// The playable URL comes from GET /api/app/playback.php and nowhere else, and
/// the answer's kind decides the path:
///
/// * mp4 - a direct file that redirects to a signed URL; the player follows the
///   redirect and the result is a normal seekable file.
/// * hls - an m3u8 through the site's proxy whose segment URLs point at a CDN
///   and answer as image/jpeg while the bytes are MPEG-TS. Nothing here sniffs a
///   segment's type; the player trusts the playlist.
/// * embed - an HTML page. It is never handed to the player: it gets a message
///   and a button that opens it in the browser.
///
/// There is no quality picker: every quality URL on the site is byte-identical
/// per episode, so a picker would be a control that does nothing.
class WatchScreen extends StatefulWidget {
  const WatchScreen(
      {super.key, required this.episode, this.playlist = const <Episode>[]});

  final Episode episode;
  final List<Episode> playlist;

  @override
  State<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends State<WatchScreen> {
  static const Duration _seekStep = Duration(seconds: 10);

  PlaybackService? _service;
  bool _fullscreen = false;
  bool _controlsVisible = true;
  Timer? _hideControls;
  Offset? _doubleTapAt;
  bool _pipAvailable = false;

  PlaybackService get _player => _service!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _service = AppScope.playbackOf(context);
      _service!.revision.addListener(_onServiceChanged);
      final current = _service!.episode;
      if (current == null || current.id != widget.episode.id) {
        await _service!.open(widget.episode, playlist: widget.playlist);
      }
      if (kDebugMode) {
        debugPrint('player: episode ${widget.episode.id} '
            'kind ${_service!.source?.kind.name ?? "?"}');
      }
      _probePip();
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _hideControls?.cancel();
    _service?.revision.removeListener(_onServiceChanged);
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _onServiceChanged() {
    if (mounted) setState(() {});
  }

  // --------------------------------------------------------------- controls

  void _showControls({bool keep = false}) {
    _hideControls?.cancel();
    if (!_controlsVisible && mounted) setState(() => _controlsVisible = true);
    if (!keep) _scheduleHide();
  }

  void _scheduleHide() {
    _hideControls?.cancel();
    _hideControls = Timer(const Duration(milliseconds: 3500), () {
      final controller = _player.controller;
      if (!mounted || controller == null || !controller.value.isPlaying) return;
      setState(() => _controlsVisible = false);
    });
  }

  Future<void> _setFullscreen(bool value) async {
    if (_fullscreen == value) return;
    setState(() => _fullscreen = value);
    if (value) {
      await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  Future<void> _probePip() async {
    try {
      final available = await Floating().isPipAvailable;
      if (mounted) setState(() => _pipAvailable = available);
    } catch (_) {
      // No PiP on this device or platform: the button simply never appears.
    }
  }

  /// Shrinks the player into the system picture-in-picture window. The system
  /// keeps the same surface alive, so the stream carries on.
  Future<void> _enterPip() async {
    try {
      await Floating().enable(const ImmediatePiP());
    } catch (_) {
      // Older devices have no PiP; the button is only shown when it exists.
    }
  }

  Future<void> _openEmbed(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _seekBy(Duration delta) {
    final controller = _player.controller;
    if (controller == null) return;
    final value = controller.value;
    final target = value.position + delta;
    final clamped = target < Duration.zero
        ? Duration.zero
        : (value.duration > Duration.zero && target > value.duration
            ? value.duration
            : target);
    controller.seekTo(clamped);
    _showControls(keep: true);
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final player = _service;
    if (player == null) {
      return const Scaffold(backgroundColor: Colors.black);
    }
    if (_fullscreen) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: _surface(l10n, player, fullscreen: true),
      );
    }
    final episode = player.episode ?? widget.episode;
    return Scaffold(
      backgroundColor: Colors.black,
      body: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          AspectRatio(aspectRatio: 16 / 9, child: _surface(l10n, player)),
          _details(l10n, player, episode),
          _episodeList(l10n, player),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _surface(L10n l10n, PlaybackService player,
      {bool fullscreen = false}) {
    final episode = player.episode ?? widget.episode;
    final controller = player.controller;
    final playing =
        controller != null && controller.value.isInitialized && !player.loading;

    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          // The episode's own artwork stays behind everything, so a slow start
          // shows the episode instead of a black rectangle.
          AppImage(url: episode.thumbnail),
          if (player.isEmbed)
            _embedState(l10n, player)
          else if (player.failureCode != null && !player.loading)
            _failedState(l10n, player)
          else if (player.loading || !playing)
            _loadingState(l10n, player)
          else
            _video(l10n, player, fullscreen: fullscreen),
          if (!fullscreen)
            Positioned(
              top: 6,
              right: 6,
              child: Row(
                children: <Widget>[
                  if (_pipAvailable)
                    _RoundButton(
                      icon: Icons.picture_in_picture_alt_rounded,
                      tooltip: l10n.get('watch_pip'),
                      onPressed: _enterPip,
                    ),
                  _RoundButton(
                    icon: Icons.fullscreen_rounded,
                    tooltip: l10n.get('watch_fullscreen'),
                    onPressed: () => _setFullscreen(true),
                  ),
                ],
              ),
            ),
          if (kDebugMode && player.source != null)
            Positioned(
              left: 8,
              bottom: 6,
              child: Text(
                'episode ${episode.id} · ${player.source!.kind.name}',
                style: const TextStyle(color: Colors.white24, fontSize: 9),
              ),
            ),
        ],
      ),
    );
  }

  Widget _loadingState(L10n l10n, PlaybackService player) {
    final throttled = player.failureCode == 'THROTTLED';
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.55),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                  strokeWidth: 2.4, color: Colors.white),
            ),
            if (throttled) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                l10n.get('watch_throttled'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _embedState(L10n l10n, PlaybackService player) {
    final source = player.source;
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.72),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.open_in_new_rounded,
                  color: Colors.white70, size: 26),
              const SizedBox(height: 10),
              Text(
                l10n.get('watch_embed_title'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white, fontSize: 13, height: 1.5),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: source == null ? null : () => _openEmbed(source.url),
                icon: const Icon(Icons.public_rounded, size: 18),
                label: Text(l10n.get('watch_open_browser')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _failedState(L10n l10n, PlaybackService player) {
    final source = player.source;
    final canRetry = source != null && source.hasFallback;
    final message = switch (player.failureCode) {
      'EPISODE_NOT_FOUND' => l10n.get('watch_gone'),
      'NO_PLAYBACK_SOURCE' => l10n.get('watch_no_source'),
      'THROTTLED' => l10n.get('watch_throttled'),
      _ => l10n.get('watch_failed'),
    };
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.72),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.videocam_off_rounded,
                  color: Colors.white54, size: 26),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white70, fontSize: 12.5, height: 1.5),
              ),
              if (player.failureDetail != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  player.failureDetail!,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white38, fontSize: 10),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  if (canRetry)
                    FilledButton(
                      onPressed: () => player.jumpTo(player.index),
                      child: Text(l10n.get('action_retry')),
                    )
                  else
                    OutlinedButton(
                      onPressed: () => player.jumpTo(player.index),
                      child: Text(l10n.get('action_retry')),
                    ),
                  if (player.hasNext)
                    OutlinedButton.icon(
                      onPressed: player.next,
                      icon: const Icon(Icons.skip_next_rounded, size: 16),
                      label: Text(l10n.get('watch_next')),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _video(L10n l10n, PlaybackService player, {bool fullscreen = false}) {
    final controller = player.controller!;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_controlsVisible) {
          setState(() => _controlsVisible = false);
        } else {
          _showControls();
        }
      },
      onDoubleTapDown: (details) => _doubleTapAt = details.localPosition,
      onDoubleTap: () {
        final width = MediaQuery.sizeOf(context).width;
        final at = _doubleTapAt;
        final forward = at == null || at.dx >= width / 2;
        _seekBy(forward ? _seekStep : -_seekStep);
        _doubleTapAt = null;
      },
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Center(
            child: AspectRatio(
              aspectRatio: controller.value.aspectRatio > 0
                  ? controller.value.aspectRatio
                  : 16 / 9,
              child: VideoPlayer(controller),
            ),
          ),
          AnimatedOpacity(
            opacity: _controlsVisible ? 1 : 0,
            duration: const Duration(milliseconds: 180),
            child: IgnorePointer(
              ignoring: !_controlsVisible,
              child: _overlay(l10n, player, controller, fullscreen: fullscreen),
            ),
          ),
        ],
      ),
    );
  }

  Widget _overlay(
    L10n l10n,
    PlaybackService player,
    VideoPlayerController controller, {
    required bool fullscreen,
  }) {
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final total = value.duration.inMilliseconds.toDouble();
        final max = total <= 0 ? 1.0 : total;
        final position =
            value.position.inMilliseconds.toDouble().clamp(0.0, max);
        final buffered = value.buffered.isEmpty
            ? 0.0
            : value.buffered.last.end.inMilliseconds.toDouble().clamp(0.0, max);
        final episode = player.episode ?? widget.episode;
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 12),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Colors.black54, Colors.transparent],
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    if (fullscreen)
                      _RoundButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: l10n.get('watch_exit_fullscreen'),
                        onPressed: () => _setFullscreen(false),
                      ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        episode.title.trim().isNotEmpty
                            ? episode.title
                            : episode.seriesTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 12.5),
                      ),
                    ),
                    _RoundButton(
                      icon: fullscreen
                          ? Icons.fullscreen_exit_rounded
                          : Icons.fullscreen_rounded,
                      tooltip: l10n.get('watch_fullscreen'),
                      onPressed: () => _setFullscreen(!fullscreen),
                    ),
                  ],
                ),
              ),
            ),
            Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  _RoundButton(
                    icon: Icons.replay_10_rounded,
                    tooltip: l10n.get('watch_back_10'),
                    onPressed: () => _seekBy(-_seekStep),
                  ),
                  const SizedBox(width: 18),
                  GestureDetector(
                    onTap: () {
                      if (value.isPlaying) {
                        player.pause();
                        _showControls(keep: true);
                      } else {
                        player.play();
                        _scheduleHide();
                      }
                    },
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Icon(
                        value.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                  ),
                  const SizedBox(width: 18),
                  _RoundButton(
                    icon: Icons.forward_10_rounded,
                    tooltip: l10n.get('watch_forward_10'),
                    onPressed: () => _seekBy(_seekStep),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                padding: const EdgeInsets.fromLTRB(8, 18, 8, 2),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: <Color>[Colors.black87, Colors.transparent],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      height: 22,
                      child: Stack(
                        alignment: Alignment.center,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: LinearProgressIndicator(
                              value: max <= 1
                                  ? 0
                                  : (buffered / max).clamp(0.0, 1.0),
                              minHeight: 3,
                              backgroundColor: Colors.white12,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                  Colors.white30),
                            ),
                          ),
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 3,
                              thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 6),
                              overlayShape: SliderComponentShape.noOverlay,
                              activeTrackColor: Colors.white,
                              inactiveTrackColor: Colors.transparent,
                              thumbColor: Colors.white,
                            ),
                            child: Slider(
                              value: position,
                              max: max,
                              onChanged: (next) => player
                                  .seek(Duration(milliseconds: next.round())),
                              onChangeStart: (_) => _showControls(keep: true),
                              onChangeEnd: (_) => _scheduleHide(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
                      child: Row(
                        children: <Widget>[
                          Text(
                            '${L10n.clock(value.position)} / ${L10n.clock(value.duration)}',
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 11),
                          ),
                          const Spacer(),
                          if (player.hasPrevious)
                            _RoundButton(
                              icon: Icons.skip_previous_rounded,
                              tooltip: l10n.get('watch_previous'),
                              onPressed: player.previous,
                            ),
                          if (player.hasNext)
                            _RoundButton(
                              icon: Icons.skip_next_rounded,
                              tooltip: l10n.get('watch_next'),
                              onPressed: player.next,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _details(L10n l10n, PlaybackService player, Episode episode) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            episode.title.trim().isNotEmpty
                ? episode.title
                : episode.seriesTitle,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '${l10n.get('series_episode')} ${episode.episodeNumber}'
            ' · ${L10n.views(episode.views)} ${l10n.get('series_views')}'
            '${episode.duration > 0 ? ' · ${episode.duration} ${l10n.get('min_short')}' : ''}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
          ),
          if (episode.description.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              episode.description,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.75),
                    height: 1.45,
                  ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            l10n.get('series_episodes'),
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _episodeList(L10n l10n, PlaybackService player) {
    final scheme = Theme.of(context).colorScheme;
    final queue =
        player.playlist.isEmpty ? <Episode>[widget.episode] : player.playlist;
    return Column(
      children: List<Widget>.generate(queue.length, (index) {
        final episode = queue[index];
        final current = player.episode?.id == episode.id;
        return ListTile(
          dense: true,
          selected: current,
          leading: SizedBox(
            width: 84,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: AppImage(
                  url: episode.thumbnail, radius: BorderRadius.circular(6)),
            ),
          ),
          title: Text(
            '${l10n.get('series_episode')} ${episode.episodeNumber}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            episode.seriesTitle.trim().isNotEmpty
                ? episode.seriesTitle
                : episode.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: current
              ? Icon(Icons.equalizer_rounded, size: 18, color: scheme.secondary)
              : null,
          onTap: () => player.jumpTo(index),
        );
      }),
    );
  }
}

/// A small round icon button that reads on top of video.
class _RoundButton extends StatelessWidget {
  const _RoundButton(
      {required this.icon, required this.onPressed, this.tooltip});

  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = IconButton(
      color: Colors.white,
      iconSize: 22,
      icon: Icon(icon),
      onPressed: onPressed,
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}
