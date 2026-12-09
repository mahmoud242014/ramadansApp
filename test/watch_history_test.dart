import 'package:flutter_test/flutter_test.dart';
import 'package:ramadans_app/data/watch_history.dart';
import 'package:ramadans_app/data/watch_progress.dart';
import 'package:ramadans_app/models.dart';

HistoryEntry entry({
  int episodeId = 10,
  int seriesId = 58,
  int episodeNumber = 3,
  int position = 900,
  bool finished = false,
  String updated = '2026-12-08 22:00:00',
}) {
  return HistoryEntry.fromJson(<String, dynamic>{
    'episode_id': episodeId,
    'series_id': seriesId,
    'series_title': 'كسرة',
    'episode_number': episodeNumber,
    'episode_title': 'من مسلسل كسرة',
    'poster': 'https://example.test/p.jpg',
    'thumbnail': '',
    'duration_minutes': 45,
    'last_position': position,
    'progress_percent': 33,
    'finished': finished,
    'updated_at': updated,
  });
}

Episode episode(int id, int number, {int duration = 45}) =>
    Episode.fromJson(<String, dynamic>{
      'id': id,
      'series_id': 58,
      'episode_number': number,
      'title': 'حلقة $number',
      'duration': duration,
    });

void main() {
  test('history rows parse the live shape', () {
    final row = entry(position: 900, finished: true);
    expect(row.episodeId, 10);
    expect(row.seriesId, 58);
    expect(row.position, const Duration(seconds: 900));
    expect(row.progressPercent, closeTo(0.33, 0.001));
    expect(row.finished, isTrue);
    expect(row.updatedAt, isNotNull);
    final asEpisode = row.toEpisode();
    expect(asEpisode.id, 10);
    expect(asEpisode.duration, 45);
    expect(asEpisode.seriesTitle, 'كسرة');
  });

  test('the newer stamp wins when the site and the device disagree', () {
    final local = WatchProgress(
      <int, Duration>{10: const Duration(seconds: 300)},
      <int, DateTime>{10: DateTime.parse('2026-12-08 23:00:00')},
    );
    final ledger = WatchLedger.merge(
      history: <HistoryEntry>[entry(position: 900, updated: '2026-12-08 22:00:00')],
      local: local,
    );
    // The device wrote later, so its position is the current one.
    expect(ledger.positionOf(10), const Duration(seconds: 300));
  });

  test('the site wins when its row is newer', () {
    final local = WatchProgress(
      <int, Duration>{10: const Duration(seconds: 300)},
      <int, DateTime>{10: DateTime.parse('2026-12-08 21:00:00')},
    );
    final ledger = WatchLedger.merge(
      history: <HistoryEntry>[entry(position: 900, updated: '2026-12-08 22:00:00')],
      local: local,
    );
    expect(ledger.positionOf(10), const Duration(seconds: 900));
  });

  test('signed out, the device cache is all there is', () {
    final local = WatchProgress(<int, Duration>{10: const Duration(seconds: 600)});
    final ledger = WatchLedger.fromLocal(local);
    expect(ledger.positionOf(10), const Duration(seconds: 600));
    expect(ledger.isFinished(10), isFalse);
  });

  test('progress is a fraction of the duration, and finished is a full bar', () {
    final ledger = WatchLedger.merge(
      history: <HistoryEntry>[
        entry(episodeId: 10, position: 900),
        entry(episodeId: 11, position: 2600, finished: true),
      ],
      local: WatchProgress(const <int, Duration>{}),
    );
    expect(ledger.progressOf(episode(10, 1)), closeTo(0.333, 0.01));
    expect(ledger.progressOf(episode(11, 2)), 1.0);
    expect(ledger.progressOf(episode(12, 3)), 0);
  });

  test('resume picks the latest unfinished episode, never a finished one', () {
    final episodes = <Episode>[episode(10, 1), episode(11, 2), episode(12, 3)];
    final ledger = WatchLedger.merge(
      history: <HistoryEntry>[
        entry(episodeId: 10, episodeNumber: 1, position: 900),
        entry(episodeId: 11, episodeNumber: 2, position: 900),
        entry(episodeId: 12, episodeNumber: 3, position: 2600, finished: true),
      ],
      local: WatchProgress(const <int, Duration>{}),
    );
    expect(ledger.resumeTarget(episodes)?.id, 11);
    expect(WatchLedger.empty.resumeTarget(episodes)?.id, 10);
    expect(WatchLedger.empty.resumeTarget(const <Episode>[]), isNull);
  });
}
