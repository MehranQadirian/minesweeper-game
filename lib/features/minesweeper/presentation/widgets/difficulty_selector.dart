import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/neo_theme.dart';
import '../../../../core/design/neo_widgets.dart';
import '../../application/settings.dart';
import '../../domain/game_config.dart';

String difficultyLabel(Difficulty d) => switch (d) {
  Difficulty.beginner => 'Beginner',
  Difficulty.intermediate => 'Intermediate',
  Difficulty.expert => 'Expert',
  Difficulty.custom => 'Custom',
};

/// Presets plus custom board size editor.
class DifficultySelector extends ConsumerWidget {
  const DifficultySelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final neo = context.neo;
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final custom = settings.custom;

    String summary(Difficulty d) {
      final c = d.preset ?? custom;
      return '${difficultyLabel(d)}: ${c.cols} × ${c.rows}, ${c.mines} mines';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NeoSegmented<Difficulty>(
          value: settings.difficulty,
          onChanged: notifier.setDifficulty,
          segments: [
            for (final d in Difficulty.values)
              NeoSegment(value: d, label: difficultyLabel(d)),
          ],
        ),
        const SizedBox(height: NeoSpacing.sm),
        Text(
          summary(settings.difficulty),
          style: TextStyle(color: neo.textSecondary, fontSize: 13),
        ),
        if (settings.difficulty == Difficulty.custom) ...[
          const SizedBox(height: NeoSpacing.md),
          NeoStepper(
            label: 'Width',
            value: custom.cols,
            min: GameConfig.minSide,
            max: GameConfig.maxCols,
            onChanged: (v) => notifier.setCustom(custom.copyWith(cols: v)),
          ),
          const SizedBox(height: NeoSpacing.sm),
          NeoStepper(
            label: 'Height',
            value: custom.rows,
            min: GameConfig.minSide,
            max: GameConfig.maxRows,
            onChanged: (v) => notifier.setCustom(custom.copyWith(rows: v)),
          ),
          const SizedBox(height: NeoSpacing.sm),
          NeoStepper(
            label: 'Mines',
            value: custom.mines,
            min: 1,
            max: GameConfig.maxMinesFor(custom.rows, custom.cols),
            onChanged: (v) => notifier.setCustom(custom.copyWith(mines: v)),
          ),
        ],
      ],
    );
  }
}
