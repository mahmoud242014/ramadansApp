import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import 'api_client.dart';

/// A signed-in session. The token is the only thing the site accepts; the rest
/// is for showing who is signed in.
class AuthSession {
  const AuthSession({required this.token, required this.phone, this.displayName});

  final String token;
  final String phone;
  final String? displayName;
}

/// Why a call failed, in the terms a screen needs. The site separates a missing
/// token, an invalid token and a session that was kicked off another device, and
/// so does this: a kicked user has to be told they were signed out elsewhere,
/// not that their session quietly expired.
enum AuthFailure {
  none,

  /// The request never reached the site, or the reply was not JSON.
  network,

  /// Wrong phone or PIN.
  credentials,

  /// The site does not know this number, or the reset flow refused.
  request,

  /// No token, or a token the site no longer accepts. Sign in again.
  expired,

  /// Signed in on another device; this session was ended by the site.
  kicked,

  /// Too many PIN attempts. [AuthResult.retryAfter] says how long to wait.
  rateLimited,

  /// Anything else the site answered with.
  server,

  /// The service itself is not available (stub only).
  unavailable,
}

/// The error codes /api/app/auth.php returns, as observed on the live endpoint.
class AuthErrorCode {
  AuthErrorCode._();

  static const String authRequired = 'AUTH_REQUIRED';
  static const String authInvalid = 'AUTH_INVALID';
  static const String deviceKicked = 'DEVICE_KICKED';
  static const String pinAttempts = 'PIN_ATTEMPTS';
  static const String invalidCredentials = 'INVALID_CREDENTIALS';
  static const String pinResetFailed = 'PIN_RESET_FAILED';
  static const String invalidRequest = 'INVALID_REQUEST';
  static const String unknownAction = 'UNKNOWN_ACTION';
}

class AuthResult {
  const AuthResult._({
    this.session,
    this.error,
    this.code,
    this.failure = AuthFailure.none,
    this.retryAfter,
    this.expiresIn,
    this.channel,
    this.unavailable = false,
  });

  const AuthResult.success(AuthSession session) : this._(session: session);

  const AuthResult.failure(
    String error, {
    String? code,
    AuthFailure failure = AuthFailure.server,
    Duration? retryAfter,
  }) : this._(error: error, code: code, failure: failure, retryAfter: retryAfter);

  /// The site accepted a PIN request and sent a code. Not a session yet.
  const AuthResult.codeSent({Duration? expiresIn, String? channel})
      : this._(code: codeSentCode, expiresIn: expiresIn, channel: channel);

  const AuthResult.notAvailable(String reason)
      : this._(error: reason, failure: AuthFailure.unavailable, unavailable: true);

  final AuthSession? session;
  final String? error;

  /// The site's own error code, when it sent one.
  final String? code;

  final AuthFailure failure;

  /// Set when [failure] is [AuthFailure.rateLimited].
  final Duration? retryAfter;

  /// How long the code the site just sent stays valid.
  final Duration? expiresIn;

  /// How the code was delivered, when the site says.
  final String? channel;

  static const String codeSentCode = 'CODE_SENT';

  final bool unavailable;

  bool get isSuccess => session != null;

  bool get isKicked => failure == AuthFailure.kicked;

  bool get isExpired => failure == AuthFailure.expired;

  bool get isRateLimited => failure == AuthFailure.rateLimited;

  bool get isCodeSent => code == codeSentCode;

  @override
  String toString() => isSuccess ? 'AuthResult.success' : 'AuthResult.failure($failure, $code)';
}

/// The seam the screens use. They never see a URL or a token.
abstract class AuthService {
  ValueListenable<AuthSession?> get session;

  bool get isAvailable;

  /// Load a stored session and check it with the site. Called once at start-up.
  Future<void> restore();

  /// Step one of the reset flow: ask the site to send a PIN to [phone].
  Future<AuthResult> requestPin(String phone);

  /// Step two of the reset flow: exchange the code for a new PIN.
  Future<AuthResult> verifyPin({
    required String phone,
    required String code,
    required String newPin,
  });

  /// Sign in with phone and PIN.
  Future<AuthResult> login({required String phone, required String pin});

  /// Re-check the stored token with the site.
  Future<AuthResult> refresh();

  Future<void> logout();

  /// Keeps a session the server handed back directly, so a just-registered
  /// visitor does not have to sign in a second time.
  Future<void> adoptSession(String token, String phone, {String? name});
}

/// Talks to POST /api/app/auth.php. Every call is one JSON body with an
/// `action`, and the token travels in the Authorization header, which is what
/// the live endpoint reads (a token in the body is ignored).
/// Splits a phone number the way the site stores it: a national number plus a
/// country code, e.g. "+201146948989" -> ("+20", "1146948989").
({String countryCode, String national}) splitPhone(String input) {
  final trimmed = input.trim();
  final digits = trimmed.replaceAll(RegExp(r'[^0-9+]'), '');
  const known = <String>['+20', '+966', '+971', '+965', '+974', '+973', '+968', '+962', '+961', '+964', '+212', '+213', '+216', '+249', '+1', '+44'];
  if (digits.startsWith('+')) {
    for (final code in known) {
      if (digits.startsWith(code)) {
        return (countryCode: code, national: digits.substring(code.length));
      }
    }
    return (countryCode: '+20', national: digits.replaceFirst('+', ''));
  }
  if (digits.startsWith('00')) {
    return splitPhone('+${digits.substring(2)}');
  }
  // A local number written the way people write it: 01xxxxxxxxx.
  final local = digits.startsWith('0') ? digits.substring(1) : digits;
  return (countryCode: '+20', national: local);
}

class HttpAuthService implements AuthService {
  HttpAuthService(this._api);

  /// The PIN reset flow lives on /api/visitor.php, form-encoded, not on the
  /// JSON auth endpoint. Confirmed against the live site.
  static const String _visitorPath = 'visitor.php';
  static const String _requestPinAction = 'request_pin_reset_otp';
  static const String _verifyPinAction = 'verify_pin_reset_otp_and_set_new_pin';

  static const String _tokenKey = 'auth.token';
  static const String _phoneKey = 'auth.phone';
  static const String _nameKey = 'auth.name';
  static const String _deviceKey = 'auth.device_id';

  final ApiClient _api;
  final ValueNotifier<AuthSession?> _session = ValueNotifier<AuthSession?>(null);

  String? _token;
  String? _deviceId;

  @override
  ValueListenable<AuthSession?> get session => _session;

  @override
  bool get isAvailable => true;

  /// The current token, for calls that need one. Screens should not use this.
  String? get token => _token;

  @override
  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_tokenKey);
    if (stored == null || stored.trim().isEmpty) return;
    _token = stored;
    final result = await refresh();
    if (result.isSuccess) return;
    // A kicked session and an expired one both mean the stored token is dead.
    if (result.isKicked || result.isExpired) {
      await _forget();
    }
  }

  @override
  Future<AuthResult> requestPin(String phone) {
    final parts = splitPhone(phone);
    return _sendVisitor(
      _requestPinAction,
      <String, String>{
        'phone_number': parts.national,
        'country_code': parts.countryCode,
      },
      onSuccess: (body) {
        final seconds = body['expires_in'];
        return AuthResult.codeSent(
          expiresIn: seconds is num ? Duration(seconds: seconds.toInt()) : null,
          channel: body['channel'] == null ? null : asString(body['channel']),
        );
      },
    );
  }

  @override
  Future<AuthResult> verifyPin({
    required String phone,
    required String code,
    required String newPin,
  }) {
    final parts = splitPhone(phone);
    return _sendVisitor(
      _verifyPinAction,
      <String, String>{
        'phone_number': parts.national,
        'country_code': parts.countryCode,
        'otp_code': code.trim(),
        'new_pin': newPin.trim(),
      },
    );
  }

  /// The reset flow answers with a top-level success flag and a message rather
  /// than the auth endpoint's error object, and it logs the visitor in, so a
  /// completed reset hands back a device token to carry on with.
  Future<AuthResult> _sendVisitor(
    String action,
    Map<String, String> fields, {
    AuthResult Function(Map<String, dynamic> body)? onSuccess,
  }) async {
    ApiResponse response;
    try {
      response = await _api.postForm(
        _visitorPath,
        fields,
        query: <String, String>{'action': action},
      );
    } on ApiException catch (error) {
      return AuthResult.failure('$error', failure: AuthFailure.network);
    }

    final body = response.map;
    if (body['success'] == true) {
      final token = _pick(body, const <String>['device_token', 'token']);
      if (token != null) {
        final session = AuthSession(
          token: token,
          phone: _pick(body, const <String>['phone', 'phone_number']) ?? fields['phone_number'] ?? '',
          displayName: _pick(body, const <String>['name', 'display_name']),
        );
        await _remember(session);
        return AuthResult.success(session);
      }
      if (onSuccess != null) return onSuccess(body);
      return const AuthResult.failure('ok', failure: AuthFailure.none);
    }

    final error = body['error'] is Map ? asMap(body['error']) : <String, dynamic>{};
    final code = asString(error['code']);
    final message = asString(body['message'], asString(error['message'], 'request failed'));
    final retry = _retryAfter(error['retry_after'] ?? body['retry_after']);
    return AuthResult.failure(
      message,
      code: code.isEmpty ? null : code,
      failure: response.statusCode == 429 ? AuthFailure.rateLimited : AuthFailure.request,
      retryAfter: retry,
    );
  }

  @override
  Future<AuthResult> login({required String phone, required String pin}) async {
    final device = await _device();
    return _send('login', <String, dynamic>{
      'phone': phone.trim(),
      'pin': pin.trim(),
      'device_id': device,
      'device_name': 'Ramadans app',
    });
  }

  @override
  Future<AuthResult> refresh() => _send('refresh', const <String, dynamic>{});

  @override
  Future<void> adoptSession(String token, String phone, {String? name}) async {
    if (token.isEmpty) return;
    await _remember(AuthSession(token: token, phone: phone, displayName: name));
  }

  @override
  Future<void> logout() async {
    if (_token != null) {
      await _send('logout', const <String, dynamic>{});
    }
    await _forget();
  }

  Future<AuthResult> _send(String action, Map<String, dynamic> extra) async {
    ApiResponse response;
    try {
      response = await _api.postJson(
        'app/auth.php',
        <String, dynamic>{'action': action, ...extra},
        token: _token,
      );
    } on ApiException catch (error) {
      return AuthResult.failure('$error', failure: AuthFailure.network);
    }

    final body = response.map;
    if (body['success'] == true) {
      final data = body['data'] is Map ? asMap(body['data']) : <String, dynamic>{};
      final token = _pick(data, const <String>['token', 'access_token', 'session_token']);
      if (token == null) {
        // logout and other tokenless successes.
        return const AuthResult.failure('ok', failure: AuthFailure.none);
      }
      final session = AuthSession(
        token: token,
        phone: _pick(data, const <String>['phone', 'mobile']) ?? '',
        displayName: _pick(data, const <String>['name', 'display_name']),
      );
      await _remember(session);
      return AuthResult.success(session);
    }

    final error = body['error'] is Map ? asMap(body['error']) : <String, dynamic>{};
    final code = asString(error['code']);
    final message = asString(error['message'], 'auth failed');
    final retry = _retryAfter(error['retry_after']);

    switch (code) {
      case AuthErrorCode.deviceKicked:
        return AuthResult.failure(message, code: code, failure: AuthFailure.kicked);
      case AuthErrorCode.authInvalid:
      case AuthErrorCode.authRequired:
        return AuthResult.failure(message, code: code, failure: AuthFailure.expired);
      case AuthErrorCode.pinAttempts:
        return AuthResult.failure(
          message,
          code: code,
          failure: AuthFailure.rateLimited,
          retryAfter: retry,
        );
      case AuthErrorCode.invalidCredentials:
        return AuthResult.failure(message, code: code, failure: AuthFailure.credentials);
      case AuthErrorCode.pinResetFailed:
      case AuthErrorCode.invalidRequest:
      case AuthErrorCode.unknownAction:
        return AuthResult.failure(message, code: code, failure: AuthFailure.request);
      default:
        return AuthResult.failure(
          message.isEmpty ? 'http ${response.statusCode}' : message,
          code: code.isEmpty ? null : code,
          failure: AuthFailure.server,
        );
    }
  }

  Future<void> _remember(AuthSession session) async {
    _token = session.token;
    _session.value = session;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, session.token);
    if (session.phone.isNotEmpty) await prefs.setString(_phoneKey, session.phone);
    final name = session.displayName;
    if (name != null && name.isNotEmpty) await prefs.setString(_nameKey, name);
  }

  Future<void> _forget() async {
    _token = null;
    _session.value = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_phoneKey);
    await prefs.remove(_nameKey);
  }

  /// A stable id for the one-device rule, generated once and kept.
  Future<String> _device() async {
    final cached = _deviceId;
    if (cached != null) return cached;
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_deviceKey);
    if (stored != null && stored.isNotEmpty) {
      _deviceId = stored;
      return stored;
    }
    final random = Random.secure();
    final id = List<String>.generate(16, (_) => random.nextInt(16).toRadixString(16)).join();
    await prefs.setString(_deviceKey, id);
    _deviceId = id;
    return id;
  }

  static String? _pick(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value == null) continue;
      final text = asString(value).trim();
      if (text.isNotEmpty) return text;
      if (value is Map) {
        final nested = _pick(asMap(value), keys);
        if (nested != null) return nested;
      }
    }
    return null;
  }

  static Duration? _retryAfter(dynamic value) {
    if (value == null) return null;
    final seconds = value is num ? value.toInt() : int.tryParse(asString(value));
    if (seconds == null || seconds <= 0) return null;
    return Duration(seconds: seconds);
  }

  void dispose() => _session.dispose();
}

/// Kept for tests and for the day the endpoint disappears: it says sign-in is
/// not available instead of pretending to work. The app itself uses
/// [HttpAuthService].
class StubAuthService implements AuthService {
  final ValueNotifier<AuthSession?> _session = ValueNotifier<AuthSession?>(null);

  @override
  ValueListenable<AuthSession?> get session => _session;

  @override
  bool get isAvailable => false;

  @override
  Future<void> restore() async {}

  @override
  Future<AuthResult> requestPin(String phone) async {
    return const AuthResult.notAvailable('sign-in is not available in this build');
  }

  @override
  Future<AuthResult> verifyPin({
    required String phone,
    required String code,
    required String newPin,
  }) async {
    return const AuthResult.notAvailable('sign-in is not available in this build');
  }

  @override
  Future<AuthResult> login({required String phone, required String pin}) async {
    return const AuthResult.notAvailable('sign-in is not available in this build');
  }

  @override
  Future<AuthResult> refresh() async {
    return const AuthResult.notAvailable('sign-in is not available in this build');
  }

  @override
  Future<void> logout() async {
    _session.value = null;
  }

  @override
  Future<void> adoptSession(String token, String phone, {String? name}) async {}

  void dispose() => _session.dispose();
}
