import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ramadans_app/data/api_client.dart';
import 'package:ramadans_app/models.dart';

ApiClient clientReturning(
  Map<String, dynamic> body, {
  int status = 200,
  void Function(http.BaseRequest request, String? body)? onRequest,
}) {
  return ApiClient(
    baseUrl: 'https://example.test/api',
    httpClient: MockClient((http.Request request) async {
      onRequest?.call(request, request.body.isEmpty ? null : request.body);
      return http.Response(
        jsonEncode(body),
        status,
        headers: <String, String>{'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
}

const favoriteItem = <String, dynamic>{
  'series_id': 58,
  'title': 'Alpha',
  'poster': 'https://ramadans.site/img/a.jpg',
  'rating': '8.4',
  'year': '2024',
  'category': 'دراما',
  'episodes_count': 30,
  'last_episode': <String, dynamic>{'id': 900, 'episode_number': 30},
  'added_at': '2026-12-01 10:00:00',
};

void main() {
  test('favorites parse the documented item shape', () {
    final page = FavoritesPage.fromJson(<String, dynamic>{
      'success': true,
      'data': <String, dynamic>{
        'total': 1,
        'items': <dynamic>[favoriteItem],
      },
    });
    expect(page.total, 1);
    final item = page.items.single;
    expect(item.seriesId, 58);
    expect(item.title, 'Alpha');
    expect(item.rating, 8.4);
    expect(item.episodesCount, 30);
    expect(item.lastEpisodeNumber, 30);
    expect(item.addedAt, DateTime(2026, 12, 1, 10));
    expect(item.toSeries().id, 58);
  });

  test('favorites list sends the bearer token and survives an empty list', () async {
    late http.BaseRequest seen;
    final api = clientReturning(
      <String, dynamic>{
        'success': true,
        'data': <String, dynamic>{'total': 0, 'items': <dynamic>[]},
      },
      onRequest: (request, body) => seen = request,
    );
    final page = await api.fetchFavorites(token: 'tok-1');
    expect(page.items, isEmpty);
    expect(seen.url.path, '/api/app/favorites.php');
    expect(seen.headers['Authorization'], 'Bearer tok-1');
  });

  test('adding a favorite posts series_id and reports the status', () async {
    late String? sent;
    final api = clientReturning(
      <String, dynamic>{'status': 'added', 'series_id': 58, 'title': 'Alpha', 'total': 1},
      onRequest: (request, body) => sent = body,
    );
    final status = await api.addFavorite(token: 'tok-1', seriesId: 58);
    expect(status, 'added');
    expect(jsonDecode(sent!), <String, dynamic>{'series_id': 58});
  });

  test('removing a favorite uses DELETE with series_id', () async {
    late http.BaseRequest seen;
    late String? sent;
    final api = clientReturning(
      <String, dynamic>{'status': 'removed', 'total': 0},
      onRequest: (request, body) {
        seen = request;
        sent = body;
      },
    );
    final status = await api.removeFavorite(token: 'tok-1', seriesId: 58);
    expect(status, 'removed');
    expect(seen.method, 'DELETE');
    expect(jsonDecode(sent!), <String, dynamic>{'series_id': 58});
  });

  test('a dead token on favorites surfaces as an error, not an empty list', () async {
    final api = clientReturning(
      <String, dynamic>{
        'success': false,
        'error': <String, dynamic>{'code': 'AUTH_INVALID', 'message': 'Please sign in again'},
      },
      status: 401,
    );
    expect(
      () => api.fetchFavorites(token: 'dead'),
      throwsA(isA<ApiException>()),
    );
  });
}
