import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../app.dart';
import '../l10n/l10n.dart';
import '../models.dart';
import '../widgets/app_image.dart';

class WatchScreen extends StatefulWidget {
  const WatchScreen({super.key, required this.episode, this.playlist = const <Episode>[]});

  final Episode episode;
  final List<Episode> playlist;

  @override
  State<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends State<WatchScreen> {
  late final List<Episode> _playlist;
  late int _index;

  VideoPlayerController? _controller;
  bool _loading = true;
  bool _fullscreen = false;
  bool _advancing = false;
  String? _error;
  String? _qualityLabel;

  Episode get _episode => _playlist[_index];

  @override
  void initState() {
    super.initState();
    final playable = widget.playlist.where((item) => item.playable).toList();
    if (playable.isEmpty) {
      _playlist = <Episode>[widget.episode];
      _index = 0;
    } else {
      _playlist = playable;
      final found = playable.indexWhere((item) => item.id == widget.episode.id);
      _index = found < 0 ? 0 : found;
    }
    _load();
  }

  @override
  void dispose() {
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      controller.removeListener(_onTick);
      controller.dispose();
    }
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _load({Duration? startAt, String? qualityLabel}) async {
    final episode = _episode;
    final qualities = episode.qualities;
    if (!episode.playable || qualities.isEmpty) {
      setState(() {
        _loading = false;
        _error = null;
      });
      return;
    }

    VideoQuality chosen = qualities.first;
    if (qualityLabel != null) {
      for (final quality in qualities) {
        if (quality.label == qualityLabel) {
          chosen = quality;
          break;
        }
      }
    }

    setState(() {
      _loading = true;
      _error = null;
      _qualityLabel = chosen.label;
      _advancing = false;
    });

    final controller = VideoPlayerController.networkUrl(Uri.parse(chosen.url));
    try {
      await controller.initialize();
      if (startAt != null) await controller.seekTo(startAt);
      await controller.setLooping(false);
      await controller.play();
      controller.addListener(_onTick);
    } catch (error) {
      await controller.dispose();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
      return;
    }

    if (!mounted) {
      await controller.dispose();
      return;
    }
    final previous = _controller;
    setState(() {
      _controller = controller;
      _loading = false;
    });
    if (previous != null) {
      previous.removeListener(_onTick);
      await previous.dispose();
    }
  }

  void _onTick() {
    final controller = _controller;
    if (controller == null || !mounted || _advancing) return;
    final value = controller.value;
    if (!value.isInitialized) return;
    if (value.duration.inMilliseconds > 0 &&
        value.position >= value.duration &&
        !value.isPlaying) {
      _advancing = true;
      _next();
    }
  }

  void _togglePlay() {
    final controller = _controller;
    if (controller == null) return;
    if (controller.value.isPlaying) {
      controller.pause();
    } else {
      controller.play();
    }
  }

  Future<void> _next() async {
    if (_index + 1 >= _playlist.length) return;
    setState(() => _index += 1);
    await _load();
  }

  Future<void> _previous() async {
    if (_index <= 0) return;
    setState(() => _index -= 1);
    await _load();
  }

  Future<void> _jumpTo(int index) async {
    if (index == _index) return;
    setState(() => _index = index);
    await _load();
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final scheme = Theme.of(context).colorScheme;

    if (_fullscreen) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            children: [
              Center(child: _player(l10n)),
              Positioned(
                top: 8,
                left: 8,
                child: IconButton(
                  color: Colors.white,
                  icon: const Icon(Icons.fullscreen_exit_rounded),
                  tooltip: l10n.get('watch_exit_fullscreen'),
                  onPressed: () => _setFullscreen(false),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _episode.seriesTitle.trim().isNotEmpty ? _episode.seriesTitle : _episode.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _player(l10n),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _episode.title.trim().isNotEmpty ? _episode.title : _episode.seriesTitle,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '${l10n.get('series_episode')} ${_episode.episodeNumber}'
                  ' · ${L10n.views(_episode.views)} ${l10n.get('series_views')}'
                  '${_episode.duration > 0 ? ' · ${_episode.duration} ${l10n.get('min_short')}' : ''}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurface.withValues(alpha: 0.6),
                      ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _index > 0 ? _previous : null,
                        icon: const Icon(Icons.skip_previous_rounded, size: 18),
                        label: Text(l10n.get('watch_previous')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _index + 1 < _playlist.length ? _next : null,
                        icon: const Icon(Icons.skip_next_rounded, size: 18),
                        label: Text(l10n.get('watch_next')),
                      ),
                    ),
                  ],
                ),
                if (_episode.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    _episode.description,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurface.withValues(alpha: 0.75),
                          height: 1.45,
                        ),
                  ),
                ],
                const SizedBox(height: 18),
                Text(
                  l10n.get('series_episodes'),
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          ...List<Widget>.generate(_playlist.length, (index) {
            final episode = _playlist[index];
            final current = index == _index;
            return ListTile(
              dense: true,
              selected: current,
              leading: SizedBox(
                width: 84,
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: AppImage(url: episode.thumbnail, radius: BorderRadius.circular(6)),
                ),
              ),
              title: Text(
                '${l10n.get('series_episode')} ${episode.episodeNumber}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                episode.seriesTitle.trim().isNotEmpty ? episode.seriesTitle : episode.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: current
                  ? Icon(Icons.equalizer_rounded, size: 18, color: scheme.secondary)
                  : null,
              onTap: () => _jumpTo(index),
            );
          }),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _player(L10n l10n) {
    final controller = _controller;
    final ratio = (controller != null &&
            controller.value.isInitialized &&
            controller.value.aspectRatio > 0)
        ? controller.value.aspectRatio
        : 16 / 9;

    Widget content;
    if (_loading) {
      content = const ColoredBox(
        color: Colors.black,
        child: Center(
          child: SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
          ),
        ),
      );
    } else if (controller == null || _error != null || !_episode.playable) {
      content = ColoredBox(
        color: Colors.black,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.videocam_off_rounded, color: Colors.white54, size: 28),
                const SizedBox(height: 8),
                Text(
                  _episode.playable ? l10n.get('error_title') : l10n.get('watch_no_source'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white38, fontSize: 10),
                  ),
                ],
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => _load(),
                  child: Text(l10n.get('action_retry')),
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      content = Stack(
        fit: StackFit.expand,
        children: [
          VideoPlayer(controller),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _togglePlay,
            child: const SizedBox.expand(),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _controls(controller),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: Row(
              children: [
                _qualityButton(l10n),
                IconButton(
                  color: Colors.white,
                  icon: Icon(_fullscreen
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded),
                  tooltip: l10n.get('watch_fullscreen'),
                  onPressed: () => _setFullscreen(!_fullscreen),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ColoredBox(
      color: Colors.black,
      child: AspectRatio(aspectRatio: ratio, child: content),
    );
  }

  Widget _qualityButton(L10n l10n) {
    final qualities = _episode.qualities;
    if (qualities.length < 2) return const SizedBox.shrink();
    final current = _qualityLabel ?? qualities.first.label;
    return PopupMenuButton<String>(
      tooltip: l10n.get('watch_quality'),
      icon: const Icon(Icons.high_quality_rounded, color: Colors.white),
      onSelected: (label) =>
          _load(startAt: _controller?.value.position, qualityLabel: label),
      itemBuilder: (context) => qualities
          .map((quality) => PopupMenuItem<String>(
                value: quality.label,
                child: Row(
                  children: [
                    Text(quality.label),
                    if (quality.label == current) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.check_rounded, size: 16),
                    ],
                  ],
                ),
              ))
          .toList(),
    );
  }

  Widget _controls(VideoPlayerController controller) {
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final total = value.duration.inMilliseconds.toDouble();
        final max = total <= 0 ? 1.0 : total;
        final position = value.position.inMilliseconds.toDouble().clamp(0.0, max);
        return Container(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 2),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Colors.transparent,
                Colors.black.withValues(alpha: 0.78),
              ],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    color: Colors.white,
                    icon: Icon(value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                    onPressed: _togglePlay,
                  ),
                  Text(
                    '${L10n.clock(value.position)} / ${L10n.clock(value.duration)}',
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                  const Spacer(),
                ],
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 2.5,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                  overlayShape: SliderComponentShape.noOverlay,
                  activeTrackColor: Colors.white,
                  inactiveTrackColor: Colors.white24,
                  thumbColor: Colors.white,
                ),
                child: Slider(
                  value: position,
                  max: max,
                  onChanged: (next) => controller.seekTo(Duration(milliseconds: next.round())),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
