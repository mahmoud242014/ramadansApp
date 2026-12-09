import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../data/auth.dart';

/// Sign in with a phone number and PIN, or reset the PIN with a code the site
/// sends by SMS.
///
/// Both paths use the contract confirmed against the live site: the PIN reset
/// is a form post to /api/visitor.php, and a completed reset hands back a device
/// token that is already a session, so the user does not sign in twice.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _pin = TextEditingController();
  final TextEditingController _code = TextEditingController();
  final TextEditingController _newPin = TextEditingController();

  bool _resetting = false;
  bool _codeSent = false;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    _phone.dispose();
    _pin.dispose();
    _code.dispose();
    _newPin.dispose();
    super.dispose();
  }

  AuthService get _auth => AppScope.of(context).auth;

  String _message(AuthResult result) {
    final retry = result.retryAfter;
    if (result.isRateLimited && retry != null) {
      final minutes = (retry.inSeconds / 60).ceil();
      return 'Too many attempts. Try again in about $minutes minute${minutes == 1 ? '' : 's'}.';
    }
    return result.error ?? 'Something went wrong.';
  }

  Future<void> _signIn() async {
    final phone = _phone.text.trim();
    final pin = _pin.text.trim();
    if (phone.length < 6 || pin.length < 4) {
      setState(() => _error = 'Enter your phone number and PIN.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    final result = await _auth.login(phone: phone, pin: pin);
    if (!mounted) return;
    if (result.isSuccess) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = _message(result);
    });
  }

  Future<void> _requestCode() async {
    final phone = _phone.text.trim();
    if (phone.length < 6) {
      setState(() => _error = 'Enter your phone number first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    final result = await _auth.requestPin(phone);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.isCodeSent) {
        _codeSent = true;
        _notice = 'Code sent. It is valid for a few minutes.';
      } else {
        _error = _message(result);
      }
    });
  }

  Future<void> _finishReset() async {
    final phone = _phone.text.trim();
    final code = _code.text.trim();
    final newPin = _newPin.text.trim();
    if (code.length < 4 || newPin.length < 4) {
      setState(() => _error = 'Enter the code and a new PIN of 4 to 6 digits.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await _auth.verifyPin(phone: phone, code: code, newPin: newPin);
    if (!mounted) return;
    if (result.isSuccess) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = _message(result);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.get('settings_sign_in'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
        children: [
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+]'))],
            decoration: const InputDecoration(
              labelText: 'Phone number',
              hintText: '+201000000000',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          if (!_resetting) ...[
            TextField(
              controller: _pin,
              keyboardType: TextInputType.number,
              obscureText: true,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'PIN',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _signIn,
              child: _busy
                  ? const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Sign in'),
            ),
            TextButton(
              onPressed: _busy ? null : () => setState(() {
                _resetting = true;
                _error = null;
                _notice = null;
              }),
              child: const Text('Forgot your PIN?'),
            ),
          ] else ...[
            if (!_codeSent) ...[
              Text(
                'We will send a code by SMS to this number.',
                style: TextStyle(color: scheme.onSurface.withValues(alpha: 0.7)),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy ? null : _requestCode,
                child: const Text('Send code'),
              ),
            ] else ...[
              TextField(
                controller: _code,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Code from the SMS',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _newPin,
                keyboardType: TextInputType.number,
                obscureText: true,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'New PIN (4 to 6 digits)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _finishReset,
                child: const Text('Set PIN and sign in'),
              ),
            ],
            TextButton(
              onPressed: _busy ? null : () => setState(() {
                _resetting = false;
                _codeSent = false;
                _error = null;
                _notice = null;
              }),
              child: const Text('Back to sign in'),
            ),
          ],
          if (_notice != null) ...[
            const SizedBox(height: 14),
            Text(_notice!, style: TextStyle(color: scheme.secondary)),
          ],
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(_error!, style: TextStyle(color: scheme.error)),
          ],
        ],
      ),
    );
  }
}
