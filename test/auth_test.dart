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
        'message': 'too many attempts',
        'retry_after': 754,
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

  test('the PIN reset flow is a form post to visitor.php, not JSON to auth.php', () async {
    late http.Request seen;
    final api = clientReturning(
      <String, dynamic>{'success': true, 'expires_in': 900, 'channel': 'sms'},
      onRequest: (request) => seen = request,
    );
    final auth = HttpAuthService(api);

    final result = await auth.requestPin('+201146948989');

    expect(result.isCodeSent, isTrue);
    expect(result.expiresIn, const Duration(seconds: 900));
    expect(seen.url.path, '/api/visitor.php');
    expect(seen.url.queryParameters['action'], 'request_pin_reset_otp');
    expect(seen.headers['Content-Type'], contains('application/x-www-form-urlencoded'));
    expect(seen.bodyFields['phone_number'], '1146948989');
    expect(seen.bodyFields['country_code'], '+20');
  });

  test('a failed PIN request reports the site message as a request failure', () async {
    final api = clientReturning(
      <String, dynamic>{'success': false, 'message': 'number not registered'},
    );
    final auth = HttpAuthService(api);

    final result = await auth.requestPin('+201146948989');

    expect(result.failure, AuthFailure.request);
    expect(result.error, 'number not registered');
  });

  test('a completed reset signs the visitor in with the device token', () async {
    late http.Request seen;
    final api = clientReturning(
      <String, dynamic>{
        'success': true,
        'device_token': 'a' * 64,
        'phone_number': '1146948989',
      },
      onRequest: (request) => seen = request,
    );
    final auth = HttpAuthService(api);

    final result = await auth.verifyPin(phone: '+201146948989', code: '0042', newPin: '1234');

    expect(result.isSuccess, isTrue);
    expect(result.session!.token, 'a' * 64);
    expect(auth.session.value, isNotNull);
    expect(seen.url.queryParameters['action'], 'verify_pin_reset_otp_and_set_new_pin');
    expect(seen.bodyFields['otp_code'], '0042', reason: 'leading zeros must survive');
    expect(seen.bodyFields['new_pin'], '1234');
    expect(seen.bodyFields['country_code'], '+20');
  });

  test('phone numbers split the way the site stores them', () {
    expect(splitPhone('+201146948989').countryCode, '+20');
    expect(splitPhone('+201146948989').national, '1146948989');
    expect(splitPhone('01146948989').countryCode, '+20');
    expect(splitPhone('01146948989').national, '1146948989');
    expect(splitPhone('+966501234567').countryCode, '+966');
    expect(splitPhone('+966501234567').national, '501234567');
  });
}
