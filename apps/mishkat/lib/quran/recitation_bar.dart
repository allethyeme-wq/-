import 'package:flutter/material.dart';

import 'audio/recitation_controller.dart';
import 'quran_store.dart';
import 'quran_ui_helpers.dart';

/// Playback controls shown while a recitation is active.
class RecitationBar extends StatelessWidget {
  const RecitationBar({super.key, required this.player, required this.store});
  final RecitationController player;
  final QuranStore store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) {
        if (player.error != null) {
          return Material(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(player.error!, key: const ValueKey('player-error')),
            ),
          );
        }
        if (!player.active) return const SizedBox.shrink();
        final c = player.current!;
        final sura = store.data.sura(c.sura);
        return Material(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: SafeArea(
            top: false,
            child: Row(children: <Widget>[
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${player.reciter!.nameAr} — ${sura.name} ${player.playingWholeClip ? '' : arabicDigits(c.aya)}',
                  key: const ValueKey('player-title'),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                key: const ValueKey('player-prev'),
                tooltip: 'السابق',
                icon: const Icon(Icons.skip_next), // RTL: "previous" points right
                onPressed: player.previousAyah,
              ),
              IconButton(
                key: const ValueKey('player-toggle'),
                tooltip: player.playing ? 'إيقاف مؤقت' : 'متابعة',
                icon: Icon(player.playing ? Icons.pause : Icons.play_arrow),
                onPressed: player.togglePause,
              ),
              IconButton(
                key: const ValueKey('player-next'),
                tooltip: 'التالي',
                icon: const Icon(Icons.skip_previous),
                onPressed: player.nextAyah,
              ),
              IconButton(
                key: const ValueKey('player-stop'),
                tooltip: 'إيقاف',
                icon: const Icon(Icons.stop),
                onPressed: player.stop,
              ),
            ]),
          ),
        );
      },
    );
  }
}
