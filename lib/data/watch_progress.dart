import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

/// Where the visitor got to in each episode, read back from the record the
/// player writes (see PlaybackService).
///
/// This is a device-local record. The site exposes no watch history, so a
/// second device knows nothing about it, and the player clears an entry once
/// an episode is finished. Screens must present it as progress on this device,
/// never as a server-side "watched" flag.
class WatchProgress {
  const WatchProgress(this._positions,
      [this._updated = const <int, DateTime>{}]);

  final Map<int, Duration> _positions;
  final Map<int, DateTime> _updated;

  static const String keyPrefix = 'ramadans.watch.position.';
  static const String updatedPrefix = 'ramadans.watch.updated.';

  static const WatchProgress empty = WatchProgress(<int, Duration>{});

  static Future<WatchProgress> load() async {
    final prefs = await SharedPreferences.getInstance();
    final positions = <int, Duration>{};
    final updated = <int, DateTime>{};
    for (final key in prefs.getKeys()) {
      if (!key.startsWith(keyPrefix)) continue;
      final id = int.tryParse(key.substring(keyPrefix.length));
      final seconds = prefs.getInt(key);
      if (id == null || seconds == null || seconds <= 0) continue;
      positions[id] = Duration(seconds: seconds);
      final stamp = prefs.getInt('$updatedPrefix$id');
      if (stamp != null) {
        updated[id] = DateTime.fromMillisecondsSinceEpoch(stamp);
      }
    }
    return WatchProgress(positions, updated);
  }

  bool get isEmpty => _positions.isEmpty;

  Iterable<int> get episodeIds => _positions.keys;

  Duration? positionOf(int episodeId) => _positions[episodeId];

  /// When this device last wrote the position, if it recorded a stamp.
  DateTime? updatedOf(int episodeId) => _updated[episodeId];

  bool hasProgress(Episode episode) => _positions.containsKey(episode.id);

  /// How far into the episode the visitor got, 0..1. The site reports duration
  /// in minutes; an episode without one shows no progress rather than a guess.
  double progressOf(Episode episode) {
    final position = _positions[episode.id];
    if (position == null) return 0;
    final totalSeconds = episode.duration * 60;
    if (totalSeconds <= 0) return 0;
    return (position.inSeconds / totalSeconds).clamp(0.0, 1.0);
  }

  /// The episode to open: the latest one with a saved position, else the first.
  /// Episodes carry no timestamps here, so "latest" means highest episode
  /// number, which is the order the site publishes them in.
  Episode? resumeTarget(List<Episode> episodes) {
    if (episodes.isEmpty) return null;
    Episode? best;
    for (final episode in episodes) {
      if (!_positions.containsKey(episode.id)) continue;
      if (best == null || episode.episodeNumber > best.episodeNumber) {
        best = episode;
      }
    }
    return best ?? episodes.first;
  }
}
