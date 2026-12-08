import 'package:flutter/foundation.dart';

/// A signed-in session. Phase 2 fills this from the site's token endpoint.
class AuthSession {
  const AuthSession({required this.token, required this.phone, this.displayName});

  final String token;
  final String phone;
  final String? displayName;
}

class AuthResult {
  const AuthResult._({this.session, this.error, this.unavailable = false});

  const AuthResult.success(AuthSession session) : this._(session: session);

  const AuthResult.failure(String error) : this._(error: error);

  const AuthResult.notAvailable(String reason) : this._(error: reason, unavailable: true);

  final AuthSession? session;
  final String? error;
  final bool unavailable;

  bool get isSuccess => session != null;
}

/// The seam phase 2 plugs into.
///
/// Screens only ever talk to this interface, never to a token or a URL, so the
/// day the site ships `/api/auth/*` the implementation changes and the UI does
/// not. Phase 1 ships [StubAuthService], which reports that sign-in is not
/// available yet instead of pretending to work.
abstract class AuthService {
  ValueListenable<AuthSession?> get session;

  bool get isAvailable;

  Future<void> restore();

  /// Step one: ask the site to send a PIN to [phone].
  Future<AuthResult> requestPin(String phone);

  /// Step two: exchange phone + PIN for a session.
  Future<AuthResult> login({required String phone, required String pin});

  Future<void> logout();
}

class StubAuthService implements AuthService {
  final ValueNotifier<AuthSession?> _session = ValueNotifier<AuthSession?>(null);

  @override
  ValueListenable<AuthSession?> get session => _session;

  @override
  bool get isAvailable => false;

  @override
  Future<void> restore() async {
    // Nothing to restore in phase 1.
  }

  @override
  Future<AuthResult> requestPin(String phone) async {
    return const AuthResult.notAvailable('phase 2: PIN request endpoint not implemented');
  }

  @override
  Future<AuthResult> login({required String phone, required String pin}) async {
    return const AuthResult.notAvailable('phase 2: login endpoint not implemented');
  }

  @override
  Future<void> logout() async {
    _session.value = null;
  }

  void dispose() => _session.dispose();
}
