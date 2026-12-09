import '../models.dart';
import 'api_client.dart';

/// The visitor's account endpoints.
///
/// Registration and the phone lookup live on /api/app/auth.php (form encoded,
/// multipart when an avatar is attached) and answer with named codes, so the app
/// never parses Arabic error text. The PIN reset still goes through
/// /api/visitor.php, which is the only place it exists.
class VisitorApi {
  VisitorApi(this._api);

  final ApiClient _api;

  /// True when the number already has an account, so a returning visitor goes
  /// straight to the PIN instead of seeing the sign-up form.
  Future<bool> phoneExists({
    required String countryCode,
    required String phone,
  }) async {
    final response = await _api.getJson('app/auth.php', <String, String>{
      'action': 'check_phone',
      'country_code': countryCode,
      'phone_number': phone,
    });
    final body = response.map;
    if (response.isOk && body['success'] != false) {
      final data = body['data'] is Map ? asMap(body['data']) : body;
      return data['exists'] == true;
    }
    final error = _error(body, 'could not check that number');
    throw VisitorException(error.$1, error.$2);
  }

  /// Creates the account. Answers with a session token when the site's OTP step
  /// is off, or with `otpRequired: true` when it is on.
  Future<RegisterOutcome> register({
    required String countryCode,
    required String phone,
    required String name,
    required String pin,
    required String instagram,
    String gender = 'male',
    String? whatsapp,
    List<int>? avatarBytes,
    String? avatarName,
  }) async {
    final response = await _api.postMultipart(
      'app/auth.php?action=register',
      <String, String>{
        'country_code': countryCode,
        'phone_number': phone,
        'name': name,
        'pin': pin,
        'gender': gender,
        'instagram_user': instagram,
        if (whatsapp != null && whatsapp.isNotEmpty) 'whatsapp_number': whatsapp,
      },
      fieldName: 'avatar_file',
      fileBytes: avatarBytes,
      filename: avatarName,
    );
    final body = response.map;
    if (!response.isOk || body['success'] == false) {
      final error = _error(body, 'could not create the account');
      throw VisitorException(error.$1, error.$2);
    }
    final data = body['data'] is Map ? asMap(body['data']) : body;
    final visitor = data['visitor'] is Map ? asMap(data['visitor']) : <String, dynamic>{};
    return RegisterOutcome(
      otpRequired: data['otp_required'] == true,
      token: data['token'] as String?,
      visitorId: visitor['id'] is num ? (visitor['id'] as num).toInt() : null,
    );
  }

  /// Confirms the registration code and returns the session token.
  Future<String?> verifyRegistrationOtp({
    required String countryCode,
    required String phone,
    required String code,
  }) async {
    final response = await _api.postForm(
      'app/auth.php',
      <String, String>{
        'country_code': countryCode,
        'phone_number': phone,
        'otp_code': code,
      },
      query: <String, String>{'action': 'verify_registration_otp'},
    );
    final body = response.map;
    if (!response.isOk || body['success'] == false) {
      final error = _error(body, 'the code was not accepted');
      throw VisitorException(error.$1, error.$2);
    }
    final data = body['data'] is Map ? asMap(body['data']) : body;
    return data['token'] as String?;
  }

  Future<int?> requestPinResetOtp({
    required String countryCode,
    required String phone,
  }) async {
    final response = await _api.postForm('visitor.php', <String, String>{
      'action': 'request_pin_reset_otp',
      'country_code': countryCode,
      'phone_number': phone,
    });
    final body = _ok(response, 'could not send a code');
    final expires = body['expires_in'];
    return expires is num ? expires.toInt() : null;
  }

  Future<void> resetPin({
    required String countryCode,
    required String phone,
    required String code,
    required String newPin,
  }) async {
    final response = await _api.postForm('visitor.php', <String, String>{
      'action': 'verify_pin_reset_otp_and_set_new_pin',
      'country_code': countryCode,
      'phone_number': phone,
      'otp_code': code,
      'new_pin': newPin,
    });
    _ok(response, 'could not set the new PIN');
  }

  Map<String, dynamic> _ok(ApiResponse response, String fallback) {
    final body = response.map;
    if (response.isOk && body['success'] != false) return body;
    final error = _error(body, fallback);
    throw VisitorException(error.$1, error.$2);
  }

  /// The site's own message when it sends one, plus its code when it sends one.
  (String, String?) _error(Map<String, dynamic> body, String fallback) {
    final error = body['error'];
    if (error is Map) {
      final message = error['message'];
      final code = error['code'];
      return (
        message is String && message.trim().isNotEmpty ? message.trim() : fallback,
        code is String ? code : null,
      );
    }
    final direct = body['message'];
    if (direct is String && direct.trim().isNotEmpty) return (direct.trim(), null);
    return (fallback, null);
  }
}

class RegisterOutcome {
  const RegisterOutcome({required this.otpRequired, this.token, this.visitorId});

  final bool otpRequired;
  final String? token;
  final int? visitorId;
}

class VisitorException implements Exception {
  VisitorException(this.message, [this.code]);

  final String message;
  final String? code;

  @override
  String toString() => message;
}
