import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../app.dart';
import '../data/api_client.dart';
import '../models.dart';
import '../widgets/app_image.dart';

/// The signed-in visitor's profile: the fields the site lets them change, the
/// PIN, the picture, and the counts the app draws badges from.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _uniqueId = TextEditingController();
  final TextEditingController _instagram = TextEditingController();
  final TextEditingController _whatsapp = TextEditingController();

  ProfileData? _data;
  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;
  String? _error;
  String? _fieldError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _name.dispose();
    _uniqueId.dispose();
    _instagram.dispose();
    _whatsapp.dispose();
    super.dispose();
  }

  String? get _token => AppScope.of(context).auth.session.value?.token;

  void _fill(ProfileData data) {
    _name.text = data.profile.name;
    _uniqueId.text = data.profile.uniqueId;
    _instagram.text = data.profile.instagram ?? '';
    _whatsapp.text = data.profile.whatsapp ?? '';
  }

  Future<void> _load() async {
    final token = _token;
    if (token == null) {
      setState(() {
        _loading = false;
        _error = 'sign-in required';
      });
      return;
    }
    try {
      final data = await AppScope.of(context).api.fetchProfile(token: token);
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
        _error = null;
      });
      _fill(data);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    }
  }

  Future<void> _save() async {
    final token = _token;
    if (token == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppScope.l10nOf(context);
    setState(() {
      _saving = true;
      _fieldError = null;
    });
    try {
      final data = await AppScope.of(context).api.updateProfile(
            token: token,
            name: _name.text.trim(),
            uniqueId: _uniqueId.text.trim(),
            instagram: _instagram.text.trim(),
            whatsapp: _whatsapp.text.trim(),
          );
      if (!mounted) return;
      setState(() {
        _data = data;
        _saving = false;
      });
      _fill(data);
      messenger.showSnackBar(SnackBar(content: Text(l10n.get('profile_saved'))));
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        if (error.code == 'UNIQUE_ID_TAKEN') {
          _fieldError = error.message;
        }
      });
      if (error.code != 'UNIQUE_ID_TAKEN') {
        messenger.showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _pickAvatar() async {
    final token = _token;
    if (token == null) return;
    final api = AppScope.of(context).api;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppScope.l10nOf(context);
    XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 90,
      );
    } on PlatformException catch (error) {
      // A refused photo permission has to say so; doing nothing looks broken.
      final denied = error.code == 'photo_access_denied' || error.code == 'camera_access_denied';
      messenger.showSnackBar(SnackBar(
        content: Text(denied
            ? l10n.get('profile_photo_denied')
            : error.message ?? error.code),
      ));
      return;
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('$error')));
      return;
    }
    if (picked == null) return;
    setState(() => _uploading = true);
    try {
      final bytes = await picked.readAsBytes();
      await api.uploadAvatar(
            token: token,
            bytes: bytes,
            filename: picked.name.isEmpty ? 'avatar.jpg' : picked.name,
          );
      // The site hands back a new URL on every upload, so re-fetch rather than
      // trusting a cached one.
      final data = await api.fetchProfile(token: token);
      if (!mounted) return;
      setState(() {
        _data = data;
        _uploading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _uploading = false);
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _changePin() async {
    final token = _token;
    if (token == null) return;
    final l10n = AppScope.l10nOf(context);
    final messenger = ScaffoldMessenger.of(context);
    final oldPin = TextEditingController();
    final newPin = TextEditingController();
    final confirm = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.get('profile_change_pin')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _pinField(oldPin, l10n.get('profile_old_pin')),
            const SizedBox(height: 8),
            _pinField(newPin, l10n.get('profile_new_pin')),
            const SizedBox(height: 8),
            _pinField(confirm, l10n.get('profile_confirm_pin')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.get('cancel'))),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(l10n.get('profile_save'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (newPin.text != confirm.text) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.get('profile_pin_mismatch'))));
      return;
    }
    try {
      await AppScope.of(context).api.changePin(
            token: token,
            oldPin: oldPin.text,
            newPin: newPin.text,
            confirmPin: confirm.text,
          );
      messenger.showSnackBar(SnackBar(content: Text(l10n.get('profile_pin_changed'))));
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Widget _pinField(TextEditingController controller, String label) => TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        obscureText: true,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    final data = _data;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.get('profile_title'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        TextButton(onPressed: _load, child: Text(l10n.get('retry'))),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                  children: [
                    Center(
                      child: Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          CircleAvatar(
                            radius: 44,
                            backgroundColor: scheme.surfaceContainerHighest,
                            child: ClipOval(
                              child: SizedBox(
                                width: 88,
                                height: 88,
                                child: (data?.profile.avatar ?? '').isEmpty
                                    ? Center(
                                        child: Text(
                                          (data?.profile.name ?? '?').characters.first,
                                          style: Theme.of(context).textTheme.headlineMedium,
                                        ),
                                      )
                                    : AppImage(url: data!.profile.avatar!),
                              ),
                            ),
                          ),
                          IconButton.filledTonal(
                            onPressed: _uploading ? null : _pickAvatar,
                            icon: _uploading
                                ? const SizedBox(
                                    width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.photo_camera_rounded, size: 18),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (data != null)
                      Wrap(
                        spacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          _Badge(label: l10n.get('profile_badge_list'), value: data.badges.favorites),
                          _Badge(
                              label: l10n.get('profile_badge_notifications'),
                              value: data.badges.unreadNotifications),
                          _Badge(label: l10n.get('profile_badge_tickets'), value: data.badges.tickets),
                        ],
                      ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _name,
                      decoration: InputDecoration(
                        labelText: l10n.get('profile_name'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _uniqueId,
                      decoration: InputDecoration(
                        labelText: l10n.get('profile_unique_id'),
                        helperText: _fieldError,
                        errorText: _fieldError,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (_) {
                        if (_fieldError != null) setState(() => _fieldError = null);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _instagram,
                      decoration: InputDecoration(
                        labelText: l10n.get('profile_instagram'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _whatsapp,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: l10n.get('profile_whatsapp'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (data != null)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.phone_rounded),
                        title: Text(data.profile.fullPhone),
                        subtitle: data.profile.email == null ? null : Text(data.profile.email!),
                      ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(l10n.get('profile_save')),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _changePin,
                      icon: const Icon(Icons.lock_outline_rounded),
                      label: Text(l10n.get('profile_change_pin')),
                    ),
                  ],
                ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Chip(
      backgroundColor: scheme.surfaceContainerHighest,
      label: Text('$value $label'),
    );
  }
}
