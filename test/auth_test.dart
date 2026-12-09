import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ramadans_app/data/api_client.dart';
import 'package:ramadans_app/data/auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('login posts the phone, PIN and a device id, and keeps the token', () async {
    late http.Request seen;
    final api = clientReturning(
      <String, dynamic>{
        'success': true,
        'data': <String, dynamic>{'token': 'tok-123', 'phone': '201000000000', 'name': 'Mahmoud'},
      },
      onRequest: (request) => seen = request,
    );
    final auth = HttpAuthService(api);

    final result = await auth.login(phone: '201000000000', pin: '4321');

    expect(result.isSuccess, isTrue);
    expect(result.session!.token, 'tok-123');
    expect(result.session!.displayName, 'Mahmoud');
    expect(auth.session.value?.token, 'tok-123');

    final sent = jsonDecode(seen.body) as Map<String, dynamic>;
    expect(seen.url.path, '/api/app/auth.php');
    expect(sent['action'], 'login');
    expect(sent['phone'], '201000000000');
    expect(sent['pin'], '4321');
    expect((sent['device_id'] as String).isNotEmpty, isTrue);
  });

  test('a kicked session is reported as kicked, not as an expired token', () async {
    final api = clientReturning(
      <String, dynamic>{
        'success': false,
        'error': <String, dynamic>{'code': 'DEVICE_KICKED', 'message': 'signed in elsewhere'},
      },
      status: 401,
    );
    final auth = HttpAuthService(api);

    final result = await auth.refresh();

    expect(result.isSuccess, isFalse);
    expect(result.isKicked, isTrue);
    expect(result.isExpired, isFalse);
    expect(result.code, AuthErrorCode.deviceKicked);
  });

  test('an invalid token is reported as expired', () async {
    final api = clientReturning(
      <String, dynamic>{
        'success': false,
        'error': <String, dynamic>{'code': 'AUTH_INVALID', 'message': 'session invalid'},
      },
      status: 401,
    );
    final auth = HttpAuthService(api);

    final result = await auth.refresh();

    expect(result.isExpired, isTrue);
    expect(result.isKicked, isFalse);
  });

  test('the token travels in the Authorization header, not the body', () async {
    final requests = <http.Request>[];
    final api = clientReturning(
      <String, dynamic>{
        'success': true,
        'data': <String, dynamic>{'token': 'tok-456', 'phone': '201000000000'},
      },
      onRequest: requests.add,
    );
    final auth = HttpAuthService(api);

    await auth.login(phone: '201000000000', pin: '1111');
    await auth.refresh();

    expect(requests.length, 2);
    expect(requests[0].headers['Authorization'], isNull);
    expect(requests[1].headers['Authorization'], 'Bearer tok-456');
    expect((jsonDecode(requests[1].body) as Map<String, dynamic>)['token'], isNull);
  });

  test('too many PIN attempts carries the wait instead of retrying', () async {
    var calls = 0;
    final api = clientReturning(
      <String, dynamic>{
        'success': false,
        'error': <String, dynamic>{
          'code': 'PIN_ATTEMPTS',
          'message': 'too many attempts',
          'retry_after': 754,
        },
      },
      status: 429,
      onRequest: (_) => calls++,
    );
    final auth = HttpAuthService(api);

    final result = await auth.requestPin('201000000000');

    expect(result.isRateLimited, isTrue);
    expect(result.retryAfter, const Duration(seconds: 754));
    expect(calls, 1, reason: 'the client must not retry by itself');
  });

  test('wrong credentials are their own failure', () async {
    final api = clientReturning(
      <String, dynamic>{
        'success': false,
        'error': <String, dynamic>{'code': 'INVALID_CREDENTIALS', 'message': 'wrong phone or PIN'},
      },
      status: 401,
    );
    final auth = HttpAuthService(api);

    final result = await auth.login(phone: '201000000000', pin: '0000');

    expect(result.failure, AuthFailure.credentials);
    expect(result.isExpired, isFalse);
  });

  test('requesting a PIN for an unknown number is a request failure', () async {
    final api = clientReturning(
      <String, dynamic>{
        'success': false,
        'error': <String, dynamic>{'code': 'PIN_RESET_FAILED', 'message': 'number not registered'},
      },
      status: 400,
    );
    final auth = HttpAuthService(api);

    final result = await auth.requestPin('201000000000');

    expect(result.failure, AuthFailure.request);
    expect(result.code, AuthErrorCode.pinResetFailed);
  });
}
