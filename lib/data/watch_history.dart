import '../models.dart';
import 'api_client.dart';
import 'auth.dart';
import 'watch_progress.dart';

/// What the app knows about one episode's playhead.
class WatchMark {
  const WatchMark({
    required this.position,
    required this.updatedAt,
    required this.finished,
  });

  final Duration position;
  final DateTime? updatedAt;
  final bool finished;
}

/// Progress for every episode the visitor has touched, merged from the site's
/// own history and this device's cache.
class WatchLedger {
  const WatchLedger(this._marks);

  final Map<int, WatchMark> _marks;

  static const WatchLedger empty = WatchLedger(<int, WatchMark>{});

  bool get isEmpty => _marks.isEmpty;

  Duration? positionOf(int episodeId) => _marks[episodeId]?.position;

  bool hasProgress(int episodeId) => _marks.containsKey(episodeId);

  bool isFinished(int episodeId) => _marks[episodeId]?.finished ?? false;

  /// 0..1. A finished episode reads as a full bar; the site's duration is in
  /// minutes, and an episode without one shows no bar rather than a guess.
  double progressOf(Episode episode) {
    final mark = _marks[episode.id];
    if (mark == null) return 0;
    if (mark.finished) return 1;
    final totalSeconds = episode.duration * 60;
    if (totalSeconds <= 0) return 0;
    return (mark.position.inSeconds / totalSeconds).clamp(0.0, 1.0);
  }

  /// The episode to open: the latest one with unfinished progress, else the
  /// first. Episodes carry no per-episode timestamps here, so "latest" means
  /// highest episode number, which is the order the site publishes them in.
  Episode? resumeTarget(List<Episode> episodes) {
    if (episodes.isEmpty) return null;
    Episode? best;
    for (final episode in episodes) {
      final mark = _marks[episode.id];
      if (mark == null || mark.finished) continue;
      if (best == null || episode.episodeNumber > best.episodeNumber) {
        best = episode;
      }
    }
    return best ?? episodes.first;
  }

  /// The site is the source of truth when the two disagree: the newer stamp
  /// wins, and a device entry with no stamp loses to the server's row.
  static WatchLedger merge({
    required List<HistoryEntry> history,
    required WatchProgress local,
  }) {
    final marks = <int, WatchMark>{};
    for (final entry in history) {
      if (entry.episodeId <= 0) continue;
      marks[entry.episodeId] = WatchMark(
        position: entry.position,
        updatedAt: entry.updatedAt,
        finished: entry.finished,
      );
    }
    for (final episodeId in local.episodeIds) {
      final localStamp = local.updatedOf(episodeId);
      final existing = marks[episodeId];
      final newer = existing == null ||
          (localStamp != null &&
              (existing.updatedAt == null || localStamp.isAfter(existing.updatedAt!)));
      if (!newer) continue;
      marks[episodeId] = WatchMark(
        position: local.positionOf(episodeId) ?? Duration.zero,
        updatedAt: localStamp,
        finished: false,
      );
    }
    return WatchLedger(marks);
  }

  static WatchLedger fromLocal(WatchProgress local) =>
      merge(history: const <HistoryEntry>[], local: local);
}

/// Reads progress from the site, keeps the device cache as a fallback, and
/// reports the playhead back. Signed out or offline it degrades to the cache
/// quietly: nothing here throws at a screen.
class WatchHistoryService {
  WatchHistoryService(this._api, this._auth);

  final ApiClient _api;
  final AuthService _auth;

  WatchLedger _ledger = WatchLedger.empty;
  List<HistoryEntry> _recent = const <HistoryEntry>[];

  WatchLedger get ledger => _ledger;

  /// The site's rows, newest first. Empty when signed out or offline.
  List<HistoryEntry> get recent => _recent;

  Duration? positionFor(int episodeId) => _ledger.positionOf(episodeId);

  Future<WatchLedger> load() async {
    final local = await WatchProgress.load();
    final token = _auth.session.value?.token;
    if (token == null || token.isEmpty) {
      _recent = const <HistoryEntry>[];
      _ledger = WatchLedger.fromLocal(local);
      return _ledger;
    }
    try {
      final history = await _api.fetchHistory(token: token);
      _recent = history;
      _ledger = WatchLedger.merge(history: history, local: local);
    } catch (_) {
      // Offline or refused: the device cache still answers, and the screens
      // show progress without claiming it came from the site.
      _ledger = WatchLedger.fromLocal(local);
    }
    return _ledger;
  }

  /// Best effort. A failed report must never interrupt playback.
  Future<void> report(int episodeId, Duration position) async {
    if (episodeId <= 0) return;
    final token = _auth.session.value?.token;
    try {
      await _api.reportView(
        episodeId: episodeId,
        positionSeconds: position.inSeconds,
        token: token,
      );
    } catch (_) {}
  }
}
