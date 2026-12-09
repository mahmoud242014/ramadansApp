import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

import '../data/playback.dart';
import '../models.dart';

/// Owns the one video player the app has.
///
/// It is an [AudioHandler], so the site's stream keeps playing when the app is
/// in the background: Android gets a media notification with play/pause and
/// seek, and iOS gets the lock-screen controls. It also survives navigation,
/// which is what makes the mini-player possible.
///
/// Views never own the controller. They listen to [revision] and call the
/// methods here.
class PlaybackService extends BaseAudioHandler with SeekHandler {
  PlaybackService(this._api);

  final PlaybackApi _api;

  /// Set once [AudioService.init] has built the handler.
  static PlaybackService? instance;

  static const String _positionPrefix = 'ramadans.watch.position.';
  static const String _updatedPrefix = 'ramadans.watch.updated.';

  /// Bumped on every state change, for the views to rebuild on.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// Where the app sends the playhead (the site keeps the cross-device copy).
  /// Null in tests and until the app wires it, so the player never needs the
  /// network to play.
  Future<void> Function(int episodeId, Duration position)? positionReporter;

  /// Where the app answers "where was this left off, on any device".
  Future<Duration?> Function(int episodeId)? positionResolver;

  DateTime? _lastReport;

  VideoPlayerController? _controller;
  Episode? _episode;
  PlaybackSource? _source;
  List<Episode> _queue = const <Episode>[];
  bool _loading = false;
  bool _usedFallback = false;
  String? _failureCode;
  String? _failureDetail;
  Timer? _saveTimer;

  VideoPlayerController? get controller => _controller;

  Episode? get episode => _episode;

  PlaybackSource? get source => _source;

  /// The queue the player walks through. Not named `queue`: audio_service owns
  /// that name for the media queue it publishes.
  List<Episode> get playlist => _queue;

  bool get loading => _loading;

  String? get failureCode => _failureCode;

  String? get failureDetail => _failureDetail;

  bool get hasEpisode => _episode != null;

  bool get isEmbed => _source?.isEmbed ?? false;

  int get index {
    final current = _episode;
    if (current == null) return -1;
    return _queue.indexWhere((item) => item.id == current.id);
  }

  bool get hasNext => index >= 0 && index + 1 < _queue.length;

  bool get hasPrevious => index > 0;

  void _bump() => revision.value++;

  // ------------------------------------------------------------- opening

  /// Opens [episode] and plays it. [playlist] is the queue the player walks
  /// through for next/previous and auto-advance.
  Future<void> open(Episode episode, {List<Episode>? playlist}) async {
    _queue =
        (playlist == null || playlist.isEmpty) ? <Episode>[episode] : playlist;
    _episode = episode;
    await _load();
  }

  Future<void> next() async {
    if (!hasNext) return;
    await open(_queue[index + 1], playlist: _queue);
  }

  Future<void> previous() async {
    if (!hasPrevious) return;
    await open(_queue[index - 1], playlist: _queue);
  }

  Future<void> jumpTo(int at) async {
    if (at < 0 || at >= _queue.length) return;
    await open(_queue[at], playlist: _queue);
  }

  Future<void> _load({bool forceFallback = false}) async {
    final episode = _episode;
    if (episode == null) return;
    _loading = true;
    _usedFallback = forceFallback;
    _failureCode = null;
    _failureDetail = null;
    _bump();

    final resumeFrom = await _restorePosition(episode.id);

    PlaybackSource answer;
    try {
      answer = await _api.fetch(episode.id);
    } on PlaybackException catch (error) {
      if (error.isThrottled) {
        // The proxy asked for a pause. Wait what it asked for, then ask once.
        _failureCode = 'THROTTLED';
        _bump();
        await Future<void>.delayed(
            error.retryAfter ?? const Duration(seconds: 5));
        return _load(forceFallback: forceFallback);
      }
      _fail(error.code, error.message);
      return;
    } catch (error) {
      _fail('PLAYBACK_FAILED', '$error');
      return;
    }

    _source = answer;
    _publishMediaItem();

    if (answer.isEmbed) {
      _loading = false;
      _bump();
      return;
    }
    if (!answer.isStream || answer.streamUrl.isEmpty) {
      _fail('NO_PLAYBACK_SOURCE', null);
      return;
    }
    final url = forceFallback && answer.hasFallback
        ? answer.fallbackUrl.trim()
        : answer.streamUrl;
    await _start(url, resumeFrom: resumeFrom);
  }

  Future<void> _start(String url, {Duration? resumeFrom}) async {
    final episode = _episode;
    if (episode == null) return;
    final controller = VideoPlayerController.networkUrl(Uri.parse(url));
    try {
      await controller.initialize();
      final resume = resumeFrom;
      if (resume != null &&
          controller.value.duration > resume + const Duration(seconds: 5)) {
        await controller.seekTo(resume);
      }
      await controller.setLooping(false);
      controller.addListener(_onTick);
      await controller.play();
      await _configureSession();
    } catch (error) {
      await controller.dispose();
      final answer = _source;
      if (!_usedFallback && answer != null && answer.hasFallback) {
        _usedFallback = true;
        return _start(answer.fallbackUrl.trim(), resumeFrom: resumeFrom);
      }
      _fail('PLAYBACK_FAILED', '$error');
      return;
    }

    final previous = _controller;
    _controller = controller;
    _loading = false;
    _failureCode = null;
    _failureDetail = null;
    _bump();
    _publishMediaItem();
    _publishState();
    _startSaving();
    if (previous != null) {
      previous.removeListener(_onTick);
      await previous.dispose();
    }
  }

  Future<void> _configureSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(AudioSessionConfiguration.music());
    } catch (_) {
      // Without a session the stream still plays; only the audio focus rules
      // are lost, so this is not worth failing the episode over.
    }
  }

  void _fail(String? code, String? detail) {
    _loading = false;
    _failureCode = code;
    _failureDetail = detail;
    _bump();
    playbackState.add(playbackState.value.copyWith(
      processingState: AudioProcessingState.error,
      playing: false,
    ));
  }

  void _onTick() {
    final controller = _controller;
    if (controller == null) return;
    final value = controller.value;
    if (value.hasError) {
      final answer = _source;
      if (!_usedFallback && answer != null && answer.hasFallback) {
        _usedFallback = true;
        _start(answer.fallbackUrl.trim());
        return;
      }
      _fail('PLAYBACK_FAILED', value.errorDescription);
      return;
    }
    if (value.isInitialized) {
      playbackState.add(playbackState.value.copyWith(
        playing: value.isPlaying,
        updatePosition: value.position,
        bufferedPosition:
            value.buffered.isEmpty ? Duration.zero : value.buffered.last.end,
        processingState: value.isPlaying
            ? AudioProcessingState.ready
            : (value.isBuffering
                ? AudioProcessingState.buffering
                : AudioProcessingState.ready),
      ));
      if (value.duration > Duration.zero &&
          value.position >=
              value.duration - const Duration(milliseconds: 500) &&
          !value.isPlaying) {
        if (hasNext) {
          next();
        }
      }
    }
  }

  // ------------------------------------------------- audio_service surface

  @override
  Future<void> play() async {
    await _controller?.play();
    _bump();
  }

  @override
  Future<void> pause() async {
    await _controller?.pause();
    await _savePosition(force: true);
    _bump();
  }

  @override
  Future<void> seek(Duration position) async {
    await _controller?.seekTo(position);
    _bump();
  }

  @override
  Future<void> skipToNext() => next();

  @override
  Future<void> skipToPrevious() => previous();

  @override
  Future<void> stop() async {
    await _savePosition(force: true);
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      controller.removeListener(_onTick);
      await controller.dispose();
    }
    _episode = null;
    _source = null;
    _saveTimer?.cancel();
    await super.stop();
    _bump();
  }

  void _publishMediaItem() {
    final episode = _episode;
    final answer = _source;
    if (episode == null) return;
    final duration = _controller?.value.duration;
    mediaItem.add(MediaItem(
      id: 'episode-${episode.id}',
      title: episode.title.trim().isEmpty ? episode.seriesTitle : episode.title,
      album: episode.seriesTitle,
      artist: episode.seriesTitle,
      duration: duration != null && duration > Duration.zero ? duration : null,
      artUri: episode.thumbnail.trim().isEmpty
          ? null
          : Uri.tryParse(episode.thumbnail),
      extras: <String, dynamic>{
        'episode_id': episode.id,
        'kind': answer?.kind.name ?? '',
      },
    ));
  }

  void _publishState() {
    playbackState.add(PlaybackState(
      controls: <MediaControl>[
        if (hasPrevious) MediaControl.skipToPrevious,
        if (_controller?.value.isPlaying ?? false)
          MediaControl.pause
        else
          MediaControl.play,
        if (hasNext) MediaControl.skipToNext,
        MediaControl.stop,
      ],
      systemActions: const <MediaAction>{MediaAction.seek},
      androidCompactActionIndices: const <int>[0, 1, 2],
      processingState: AudioProcessingState.ready,
      playing: _controller?.value.isPlaying ?? false,
      updatePosition: _controller?.value.position ?? Duration.zero,
    ));
  }

  // ------------------------------------------------------------ resume

  Future<Duration?> _restorePosition(int episodeId) async {
    final resolver = positionResolver;
    if (resolver != null) {
      try {
        final remote = await resolver(episodeId);
        if (remote != null && remote > Duration.zero) return remote;
      } catch (_) {}
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final seconds = prefs.getInt('$_positionPrefix$episodeId');
      if (seconds == null || seconds <= 0) return null;
      return Duration(seconds: seconds);
    } catch (_) {
      return null;
    }
  }

  Future<void> _savePosition({bool force = false}) async {
    final controller = _controller;
    final episode = _episode;
    if (controller == null || episode == null || !controller.value.isInitialized) {
      return;
    }
    final value = controller.value;
    final finished = value.duration > Duration.zero &&
        value.position >= value.duration - const Duration(seconds: 20);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (finished) {
        await prefs.remove('$_positionPrefix${episode.id}');
        await prefs.remove('$_updatedPrefix${episode.id}');
      } else {
        await prefs.setInt(
            '$_positionPrefix${episode.id}', value.position.inSeconds);
        await prefs.setInt('$_updatedPrefix${episode.id}',
            DateTime.now().millisecondsSinceEpoch);
      }
    } catch (_) {}

    // The cache above is what a signed-out visitor gets; this is the copy that
    // follows them to another device.
    final reporter = positionReporter;
    if (reporter == null) return;
    final now = DateTime.now();
    final due = force ||
        _lastReport == null ||
        now.difference(_lastReport!) >= const Duration(seconds: 30);
    if (!due) return;
    _lastReport = now;
    unawaited(reporter(episode.id, value.position));
  }

  void _startSaving() {
    _saveTimer?.cancel();
    _saveTimer =
        Timer.periodic(const Duration(seconds: 10), (_) => _savePosition());
  }
}
