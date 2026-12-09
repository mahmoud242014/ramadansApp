import 'package:flutter/material.dart';

import '../app.dart';
import '../screens/watch_screen.dart';
import '../theme/brand.dart';

/// The bar that keeps the current episode reachable while browsing.
///
/// It is a view over the one player in [AppScope.playbackOf], so it shows
/// whatever is playing and never starts a second stream.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final player = AppScope.playbackOf(context);
    return ValueListenableBuilder<int>(
      valueListenable: player.revision,
      builder: (context, _, __) {
        final episode = player.episode;
        if (episode == null) return const SizedBox.shrink();
        final controller = player.controller;
        final playing = controller?.value.isPlaying ?? false;
        final scheme = Theme.of(context).colorScheme;
        return Material(
          color: Brand.surface,
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    WatchScreen(episode: episode, playlist: player.playlist),
              ),
            ),
            child: Container(
              height: 58,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                border: Border(
                    top: BorderSide(
                        color: scheme.outlineVariant.withValues(alpha: 0.4))),
              ),
              child: Row(
                children: <Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      width: 64,
                      height: 36,
                      child: episode.thumbnail.trim().isEmpty
                          ? const ColoredBox(color: Colors.black26)
                          : Image.network(
                              episode.thumbnail,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const ColoredBox(color: Colors.black26),
                            ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Text(
                          episode.title.trim().isEmpty
                              ? episode.seriesTitle
                              : episode.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          episode.seriesTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 11,
                              color: scheme.onSurface.withValues(alpha: 0.6)),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    iconSize: 22,
                    icon: Icon(playing
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded),
                    tooltip: playing ? 'pause' : 'play',
                    onPressed: () => playing ? player.pause() : player.play(),
                  ),
                  if (player.hasNext)
                    IconButton(
                      iconSize: 22,
                      icon: const Icon(Icons.skip_next_rounded),
                      onPressed: player.next,
                    ),
                  IconButton(
                    iconSize: 20,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: player.stop,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
