import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ramadans_app/data/api_client.dart';
import 'package:ramadans_app/data/deep_link.dart';
import 'package:ramadans_app/models.dart';

ApiClient clientReturning(
  Map<String, dynamic> body, {
  int status = 200,
  void Function(http.Request request)? onRequest,
}) {
  return ApiClient(
    baseUrl: 'https://example.test/api',
    httpClient: MockClient((http.Request request) async {
      onRequest?.call(request);
      return http.Response(
        jsonEncode(body),
        status,
        headers: <String, String>{'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
}

void main() {
  test('deep links parse the two documented shapes and refuse anything else', () {
    final watch = DeepLink.parse('ramadans://watch/412');
    expect(watch?.kind, DeepLinkKind.watch);
    expect(watch?.id, 412);

    final series = DeepLink.parse('ramadans://series/58');
    expect(series?.kind, DeepLinkKind.series);
    expect(series?.id, 58);

    expect(DeepLink.parse(null), isNull);
    expect(DeepLink.parse(''), isNull);
    expect(DeepLink.parse('https://ramadans.site/watch/412'), isNull);
    expect(DeepLink.parse('/watch/412'), isNull);
    expect(DeepLink.parse('ramadans://watch/'), isNull);
    expect(DeepLink.parse('ramadans://episode/412'), isNull);
    expect(DeepLink.parse('ramadans://watch/abc'), isNull);
  });

  test('notifications parse the envelope, the muted flag and is_read', () {
    final page = NotificationsPage.fromJson(<String, dynamic>{
      'server_time': '2026-12-09 01:00:00',
      'muted': true,
      'unread_count': 3,
      'items': <dynamic>[
        <String, dynamic>{
          'id': 7,
          'title': 'حلقة جديدة',
          'message': 'الحلقة 12 من ألفا',
          'link': 'https://ramadans.site/watch/412',
          'type': 'episode',
          'image': null,
          'created_at': '2026-12-08 22:30:00',
          'is_read': 0,
          'deep_link': 'ramadans://watch/412',
        },
      ],
    });
    expect(page.muted, isTrue);
    expect(page.unreadCount, 3);
    final item = page.items.single;
    expect(item.isRead, isFalse);
    expect(item.type, 'episode');
    expect(DeepLink.parse(item.deepLink)?.id, 412);
    expect(item.createdAt, DateTime(2026, 12, 8, 22, 30));
  });

  test('marking all read posts all:true, marking one posts its ids', () async {
    final bodies = <String>[];
    final api = clientReturning(
      <String, dynamic>{'success': true},
      onRequest: (request) => bodies.add(request.body),
    );
    await api.markNotificationsRead(token: 'tok', all: true);
    await api.markNotificationsRead(token: 'tok', ids: <int>[7]);
    expect(jsonDecode(bodies[0]), <String, dynamic>{'all': true});
    expect(jsonDecode(bodies[1]), <String, dynamic>{'ids': <int>[7]});
  });

  test('the unread endpoint is its own action and carries the token', () async {
    late http.Request seen;
    final api = clientReturning(
      <String, dynamic>{'unread_count': 4, 'muted': false},
      onRequest: (request) => seen = request,
    );
    final state = await api.fetchUnread(token: 'tok-9');
    expect(state.unreadCount, 4);
    expect(state.muted, isFalse);
    expect(seen.url.queryParameters['action'], 'unread');
    expect(seen.headers['Authorization'], 'Bearer tok-9');
  });

  test('paging sends after_id and limit', () async {
    late http.Request seen;
    final api = clientReturning(
      <String, dynamic>{'muted': false, 'unread_count': 0, 'items': <dynamic>[]},
      onRequest: (request) => seen = request,
    );
    await api.fetchNotifications(token: 'tok', limit: 20, afterId: 99);
    expect(seen.url.queryParameters['limit'], '20');
    expect(seen.url.queryParameters['after_id'], '99');
  });
}
