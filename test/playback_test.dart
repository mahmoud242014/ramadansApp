import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ramadans_app/data/api_client.dart';
import 'package:ramadans_app/data/playback.dart';

/// The three answers the live endpoint gives, copied from it verbatim.
const String _mp4Body =
    '{"success":true,"data":{"episode_id":67126,"kind":"mp4","url":"https://fvideo6d.ddns.me/viewm/61/512/61512.mp4","type":"video/mp4","fallback_url":"https://ramadans.site/api/hls-proxy.php?v=2&fmt=video.mp4&seg=https%3A%2F%2Ffvideo6d.ddns.me%2Fviewm%2F61%2F512%2F61512.mp4","title":"من مسلسل المطاردة 3","episode_number":3}}';

const String _hlsBody =
    '{"success":true,"data":{"episode_id":67141,"kind":"hls","url":"https://ramadans.site/api/hls-proxy.php/stream.m3u8?v=https%3A%2F%2Fvidhls.com%2Fplayer%2Findex.php%3Fdata%3Dd3205d8cbe0734795e252aada48f23a8","type":"application/x-mpegURL","fallback_url":"","title":"من مسلسل مسلسل A Tale of Two Cities مترجم الموسم الأول","episode_number":4}}';

const String _embedBody =
    '{"success":true,"data":{"episode_id":61300,"kind":"embed","url":"https://1vid.xyz/embed-9k0zks9jl6si.html","type":"text/html","fallback_url":"","title":"الفار الطباخ - فيلم Ratatouille 2007 مدبلج","episode_number":1}}';

PlaybackApi _api(
  int status,
  String body, {
  Map<String, String> headers = const <String, String>{},
}) {
  final client = MockClient((http.Request request) async {
    expect(request.url.path, endsWith('/api/app/playback.php'));
    expect(request.url.queryParameters['episode_id'], isNotEmpty);
    return http.Response.bytes(
      utf8.encode(body),
      status,
      headers: <String, String>{
        'content-type': 'application/json; charset=utf-8',
        ...headers,
      },
    );
  });
  return PlaybackApi(ApiClient(
    httpClient: client,
    baseUrl: 'https://ramadans.site/api',
  ));
}

void main() {
  test('an mp4 answer carries its signed url and a proxy fallback', () async {
    final source = await _api(200, _mp4Body).fetch(67126);
    expect(source.kind, PlaybackKind.mp4);
    expect(source.isStream, isTrue);
    expect(source.streamUrl, 'https://fvideo6d.ddns.me/viewm/61/512/61512.mp4');
    expect(source.type, 'video/mp4');
    expect(source.hasFallback, isTrue);
    expect(source.fallbackUrl, contains('hls-proxy.php'));
    expect(source.episodeNumber, 3);
    expect(source.title, 'من مسلسل المطاردة 3');
  });

  test('an hls answer has no fallback, so a failure has nowhere to retry',
      () async {
    final source = await _api(200, _hlsBody).fetch(67141);
    expect(source.kind, PlaybackKind.hls);
    expect(source.streamUrl, contains('hls-proxy.php/stream.m3u8'));
    expect(source.type, 'application/x-mpegURL');
    expect(source.hasFallback, isFalse);
  });

  test('an embed answer is not a stream and is never handed to the player',
      () async {
    final source = await _api(200, _embedBody).fetch(61300);
    expect(source.isEmbed, isTrue);
    expect(source.isStream, isFalse);
    expect(source.streamUrl, 'https://1vid.xyz/embed-9k0zks9jl6si.html');
  });

  test('a kind this build does not know stays unplayable', () async {
    const body =
        '{"success":true,"data":{"episode_id":1,"kind":"dash","url":"https://x/y.mpd","type":"application/dash+xml","fallback_url":"","title":"t","episode_number":1}}';
    final source = await _api(200, body).fetch(1);
    expect(source.kind, PlaybackKind.unknown);
    expect(source.isStream, isFalse);
  });

  test('an episode with no source is its own refusal, not an empty player',
      () async {
    const body =
        '{"success":false,"error":{"code":"NO_PLAYBACK_SOURCE","message":"no source"}}';
    await expectLater(
      _api(422, body).fetch(5),
      throwsA(isA<PlaybackException>()
          .having((e) => e.code, 'code', 'NO_PLAYBACK_SOURCE')),
    );
  });

  test('a missing episode says so by code', () async {
    const body =
        '{"success":false,"error":{"code":"EPISODE_NOT_FOUND","message":"gone"}}';
    await expectLater(
      _api(404, body).fetch(9),
      throwsA(isA<PlaybackException>()
          .having((e) => e.code, 'code', 'EPISODE_NOT_FOUND')),
    );
  });

  test('a 429 carries the Retry-After the proxy asked for', () async {
    await expectLater(
      _api(429, '{"success":false}',
          headers: <String, String>{'retry-after': '30'}).fetch(7),
      throwsA(isA<PlaybackException>()
          .having((e) => e.isThrottled, 'throttled', isTrue)
          .having(
              (e) => e.retryAfter, 'retryAfter', const Duration(seconds: 30))),
    );
  });

  test('a stream answer with no url is refused instead of played', () async {
    const body =
        '{"success":true,"data":{"episode_id":2,"kind":"mp4","url":"","type":"video/mp4","fallback_url":"","title":"t","episode_number":1}}';
    await expectLater(
      _api(200, body).fetch(2),
      throwsA(isA<PlaybackException>()
          .having((e) => e.code, 'code', 'NO_PLAYBACK_SOURCE')),
    );
  });
}
