import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/neo_theme.dart';
import '../../../../core/design/neo_widgets.dart';
import '../../application/game_controller.dart';
import '../../domain/game_state.dart';

/// Inline win/loss message instead of a blocking dialog. Announced to screen
/// readers as a live region.
class ResultBanner extends ConsumerWidget {
  const ResultBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final neo = context.neo;
    final (status, elapsed, newBest) = ref.watch(
      gameControllerProvider.select(
        (s) => (s.game.status, s.elapsed, s.newBest),
      ),
    );

    final Widget child;
    if (status == GameStatus.won || status == GameStatus.lost) {
      final won = status == GameStatus.won;
      final message = won
          ? (newBest
                ? 'You win! New best time: $elapsed s'
                : 'You win! $elapsed s')
          : 'Boom! You hit a mine.';
      child = Semantics(
        key: ValueKey(status),
        liveRegion: true,
        label: message,
        excludeSemantics: true,
        child: NeoSurface(
          elevation: NeoElevation.pressed,
          radius: NeoRadii.md,
          padding: const EdgeInsets.symmetric(
            horizontal: NeoSpacing.md,
            vertical: NeoSpacing.sm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                won ? Icons.emoji_events_outlined : Icons.local_fire_department,
                color: won ? neo.success : neo.danger,
              ),
              const SizedBox(width: NeoSpacing.sm),
              Flexible(
                child: Text(
                  message,
                  style: TextStyle(
                    color: won ? neo.success : neo.danger,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      child = const SizedBox.shrink(key: ValueKey('none'));
    }
    final duration = NeoMotion.adapt(context, NeoMotion.medium);
    return AnimatedSize(
      duration: duration,
      curve: NeoMotion.curve,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: Curves.easeOutBack,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.85, end: 1).animate(animation),
            child: child,
          ),
        ),
        child: child,
      ),
    );
  }
}
