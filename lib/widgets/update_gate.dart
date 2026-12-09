import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app.dart';
import '../config.dart';
import '../data/api_client.dart';
import '../models.dart';

/// Checks /api/app/config.php once at start-up and blocks the app when the site
/// says this build is too old.
///
/// A failed check never blocks: a phone on a bad connection must still open the
/// app, and the site is the only thing that can say a build is unsupported.
class UpdateGate extends StatefulWidget {
  const UpdateGate({super.key, required this.api, required this.child, this.checker});

  final ApiClient api;
  final Widget child;

  /// Test seam; production reads the live config.
  final Future<AppConfigInfo?> Function(ApiClient api)? checker;

  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> {
  late final Future<AppConfigInfo?> _future = _check();

  Future<AppConfigInfo?> _check() async {
    final checker = widget.checker;
    try {
      return checker != null ? await checker(widget.api) : await widget.api.fetchAppConfig();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppConfigInfo?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final config = snapshot.data;
        if (config != null && config.blocks(AppConfig.appVersion)) {
          return _UpdateScreen(config: config);
        }
        return widget.child;
      },
    );
  }
}

class _UpdateScreen extends StatelessWidget {
  const _UpdateScreen({required this.config});

  final AppConfigInfo config;

  @override
  Widget build(BuildContext context) {
    final l10n = AppScope.l10nOf(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.system_update_rounded, size: 56, color: scheme.primary),
              const SizedBox(height: 18),
              Text(
                l10n.get('update_required_title'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              Text(
                l10n.get('update_required_body'),
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurface.withValues(alpha: 0.7)),
              ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: () => launchUrl(
                  Uri.parse(AppConfig.siteUrl),
                  mode: LaunchMode.externalApplication,
                ),
                child: Text(l10n.get('update_action')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
