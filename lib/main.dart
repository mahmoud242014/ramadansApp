import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'data/api_client.dart';
import 'data/playback.dart';
import 'playback/playback_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final api = ApiClient();
  // One player for the whole app: it keeps playing in the background and the
  // system media notification and lock screen talk to it through audio_service.
  final playback = await AudioService.init(
    builder: () => PlaybackService(PlaybackApi(api)),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'site.ramadans.playback',
      androidNotificationChannelName: 'Ramadans playback',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );
  PlaybackService.instance = playback;
  runApp(RamadansApp(api: api, playback: playback));
}
