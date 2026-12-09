import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ramadans_app/data/api_client.dart';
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

Map<String, dynamic> profilePayload({int favorites = 2, bool hide = false}) => <String, dynamic>{
      'success': true,
      'data': <String, dynamic>{
        'profile': <String, dynamic>{
          'id': 12,
          'name': 'Mahmoud',
          'unique_id': 'mahmoud.242014',
          'email': 'm@example.test',
          'phone_number': '1146948989',
          'country_code': '+20',
          'gender': 'male',
          'avatar': 'https://ramadans.site/avatars/12-v3.jpg',
          'avatar_type': 'upload',
          'created_at': '2026-01-04 12:00:00',
          'contacts': <String, dynamic>{
            'instagram': 'mahmoud',
            'whatsapp': '+201146948989',
          },
        },
        'notification_settings': <String, dynamic>{'mute_all': false},
        'comment_settings': <String, dynamic>{'hide_all_comments': hide},
        'badges': <String, dynamic>{
          'unread_notifications': 5,
          'unread_ticket_replies': 1,
          'favorites': favorites,
          'tickets': 3,
        },
      },
    };

void main() {
  test('profile parses the profile, contacts, settings and badges', () {
    final data = ProfileData.fromJson(profilePayload(hide: true));
    expect(data.profile.name, 'Mahmoud');
    expect(data.profile.uniqueId, 'mahmoud.242014');
    expect(data.profile.fullPhone, '+201146948989');
    expect(data.profile.instagram, 'mahmoud');
    expect(data.profile.whatsapp, '+201146948989');
    expect(data.profile.avatar, contains('/avatars/12-v3.jpg'));
    expect(data.badges.favorites, 2);
    expect(data.badges.unreadNotifications, 5);
    expect(data.badges.tickets, 3);
    expect(data.hideAllComments, isTrue);
  });

  test('a taken username comes back as UNIQUE_ID_TAKEN on the error', () async {
    final api = clientReturning(
      <String, dynamic>{
        'success': false,
        'error': <String, dynamic>{'code': 'UNIQUE_ID_TAKEN', 'message': 'That username is taken'},
      },
      status: 409,
    );
    try {
      await api.updateProfile(token: 'tok', uniqueId: 'taken');
      fail('expected a failure');
    } on ApiException catch (error) {
      expect(error.code, 'UNIQUE_ID_TAKEN');
      expect(error.statusCode, 409);
    }
  });

  test('saving the profile patches only the fields that changed', () async {
    final seen = <http.Request>[];
    final api = clientReturning(
      profilePayload(),
      onRequest: seen.add,
    );
    final data = await api.updateProfile(token: 'tok', name: 'Mahmoud Ali');
    final patch = seen.firstWhere((request) => request.method == 'PATCH');
    expect(jsonDecode(patch.body), <String, dynamic>{'name': 'Mahmoud Ali'});
    expect(data.profile.name, 'Mahmoud');
  });

  test('changing the PIN posts old, new and confirm to the change_pin action', () async {
    late http.Request seen;
    final api = clientReturning(
      <String, dynamic>{'success': true},
      onRequest: (request) => seen = request,
    );
    await api.changePin(token: 'tok', oldPin: '111111', newPin: '222222', confirmPin: '222222');
    expect(seen.url.queryParameters['action'], 'change_pin');
    expect(jsonDecode(seen.body), <String, dynamic>{
      'old_pin': '111111',
      'new_pin': '222222',
      'confirm_pin': '222222',
    });
  });

  test('the avatar uploads as multipart under the avatar field', () async {
    late http.Request seen;
    final api = clientReturning(
      <String, dynamic>{'success': true},
      onRequest: (request) => seen = request,
    );
    await api.uploadAvatar(token: 'tok', bytes: utf8.encode('fake-jpeg'), filename: 'a.jpg');
    expect(seen.headers['content-type'], contains('multipart/form-data'));
    expect(seen.headers['Authorization'], 'Bearer tok');
    expect(seen.body, contains('name="avatar"'));
    expect(seen.body, contains('filename="a.jpg"'));
  });
}
