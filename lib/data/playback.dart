import '../models.dart';
import 'api_client.dart';

/// What the site says an episode can be played as.
enum PlaybackKind {
  /// A plain MP4 that redirects to a signed URL. The player follows the
  /// redirect and gets a normal seekable file.
  mp4,

  /// An m3u8 through the site's proxy. The playlist's segment URLs point at a
  /// CDN, and the segments come back as image/jpeg with .jpg names while the
  /// bytes are MPEG-TS. Trust the playlist's declared type; never sniff a
  /// segment's content type.
  hls,

  /// An HTML page, not a stream. It gets its own state with a button that opens
  /// it in the browser; it is never handed to the player.
  embed,

  /// A kind this build does not know. Treated like an unplayable episode so a
  /// future kind can never be fed to the player by accident.
  unknown,
}

/// One answer from GET /api/app/playback.php.
///
/// The endpoint is the only source of a playable URL: the app never builds a
/// stream URL itself.
class PlaybackSource {
  const PlaybackSource({
    required this.episodeId,
    required this.kind,
    required this.url,
    required this.type,
    required this.fallbackUrl,
    required this.title,
    required this.episodeNumber,
  });

  final int episodeId;
  final PlaybackKind kind;
  final String url;

  /// The MIME type the site declared, e.g. application/x-mpegURL. Kept for
  /// diagnostics only; the player is chosen by [kind], never by this.
  final String type;
  final String fallbackUrl;
  final String title;
  final int episodeNumber;

  bool get isStream => kind == PlaybackKind.mp4 || kind == PlaybackKind.hls;

  bool get isEmbed => kind == PlaybackKind.embed;

  /// The site fills this only for an mp4 whose URL is not already proxied, so
  /// most episodes have no second route. An empty value means show the failure.
  bool get hasFallback => fallbackUrl.trim().isNotEmpty;

  /// The URL to hand the player first.
  String get streamUrl => url.trim();

  factory PlaybackSource.fromJson(Map<String, dynamic> json) {
    return PlaybackSource(
      episodeId: asInt(json['episode_id']),
      kind: switch (asString(json['kind']).toLowerCase()) {
        'mp4' => PlaybackKind.mp4,
        'hls' => PlaybackKind.hls,
        'embed' => PlaybackKind.embed,
        _ => PlaybackKind.unknown,
      },
      url: asString(json['url']),
      type: asString(json['type']),
      fallbackUrl: asString(json['fallback_url']),
      title: asString(json['title']),
      episodeNumber: asInt(json['episode_number']),
    );
  }
}

/// A refusal from the playback endpoint, carrying the site's own code so the
/// screen can say something specific.
class PlaybackException implements Exception {
  PlaybackException(this.message, {this.code, this.retryAfter});

  final String message;

  /// INVALID_REQUEST, EPISODE_NOT_FOUND, NO_PLAYBACK_SOURCE, THROTTLED.
  final String? code;

  /// Set on THROTTLED: how long the proxy asked us to wait before asking again.
  final Duration? retryAfter;

  bool get isThrottled => code == 'THROTTLED';

  @override
  String toString() => message;
}

/// Reads GET /api/app/playback.php. No token: the endpoint is public.
class PlaybackApi {
  PlaybackApi(this._api);

  final ApiClient _api;

  Future<PlaybackSource> fetch(int episodeId) async {
    final response = await _api.getJson('app/playback.php', <String, String>{
      'episode_id': '$episodeId',
    });
    final body = response.map;

    if (response.isOk && body['success'] != false) {
      final data = body['data'] is Map ? asMap(body['data']) : body;
      final source = PlaybackSource.fromJson(data);
      if (source.streamUrl.isEmpty && !source.isEmbed) {
        throw PlaybackException('no playable url for episode $episodeId',
            code: 'NO_PLAYBACK_SOURCE');
      }
      return source;
    }

    if (response.statusCode == 429) {
      throw PlaybackException(
        'the stream server asked us to slow down',
        code: 'THROTTLED',
        retryAfter: _retryAfter(response.headers['retry-after']),
      );
    }

    final error = body['error'] is Map ? asMap(body['error']) : body;
    final code = asString(error['code']).isEmpty
        ? _codeFor(response.statusCode)
        : asString(error['code']);
    final message = asString(error['message']);
    throw PlaybackException(
      message.isEmpty ? _messageFor(code) : message,
      code: code,
    );
  }

  static String _codeFor(int status) => switch (status) {
        400 => 'INVALID_REQUEST',
        404 => 'EPISODE_NOT_FOUND',
        422 => 'NO_PLAYBACK_SOURCE',
        _ => 'PLAYBACK_FAILED',
      };

  static String _messageFor(String code) => switch (code) {
        'INVALID_REQUEST' =>
          'the app asked for an episode the site did not understand',
        'EPISODE_NOT_FOUND' => 'this episode no longer exists',
        'NO_PLAYBACK_SOURCE' => 'this episode has no source the site can play',
        _ => 'could not get a stream for this episode',
      };

  static Duration? _retryAfter(String? header) {
    if (header == null) return null;
    final seconds = int.tryParse(header.trim());
    if (seconds != null && seconds >= 0) return Duration(seconds: seconds);
    return null;
  }
}
