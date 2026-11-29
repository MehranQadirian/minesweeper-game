import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/neo_theme.dart';
import '../../../../core/design/neo_widgets.dart';
import '../../application/game_controller.dart';
import '../../domain/game_state.dart';

String _lcd(int value) {
  final v = value.clamp(-99, 999);
  return v < 0
      ? '-${(-v).toString().padLeft(2, '0')}'
      : v.toString().padLeft(3, '0');
}

/// Remaining mines (mines minus flags).
class MineCounter extends ConsumerWidget {
  const MineCounter({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final left = ref.watch(
      gameControllerProvider.select((s) => s.game.minesLeft),
    );
    return NeoDisplay(
      text: _lcd(left),
      semanticLabel: 'Mines remaining: $left',
    );
  }
}

/// Elapsed seconds.
class TimerDisplay extends ConsumerWidget {
  const TimerDisplay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seconds = ref.watch(gameControllerProvider.select((s) => s.elapsed));
    return RepaintBoundary(
      child: NeoDisplay(
        text: _lcd(seconds),
        semanticLabel: 'Time: $seconds seconds',
      ),
    );
  }
}

/// Status face; tapping it starts a new game (like the classic smiley).
class GameFaceButton extends ConsumerWidget {
  const GameFaceButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final neo = context.neo;
    final status = ref.watch(
      gameControllerProvider.select((s) => s.game.status),
    );
    final (icon, color, label) = switch (status) {
      GameStatus.lost => (
        Icons.sentiment_very_dissatisfied,
        neo.danger,
        'Game lost',
      ),
      GameStatus.won => (
        Icons.sentiment_very_satisfied,
        neo.success,
        'Game won',
      ),
      _ => (Icons.sentiment_satisfied, neo.accent, 'Game in progress'),
    };
    return NeoButton(
      semanticLabel: '$label. New game',
      tooltip: 'New game (F2)',
      minSize: 56,
      padding: const EdgeInsets.all(NeoSpacing.sm),
      onPressed: ref.read(gameControllerProvider.notifier).restart,
      child: Icon(icon, size: 36, color: color),
    );
  }
}

/// Mine counter, face button and timer in one raised panel.
class GameHeader extends StatelessWidget {
  const GameHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return const NeoSurface(
      radius: NeoRadii.lg,
      padding: EdgeInsets.symmetric(
        horizontal: NeoSpacing.md,
        vertical: NeoSpacing.sm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          MineCounter(),
          SizedBox(width: NeoSpacing.lg),
          GameFaceButton(),
          SizedBox(width: NeoSpacing.lg),
          TimerDisplay(),
        ],
      ),
    );
  }
}
