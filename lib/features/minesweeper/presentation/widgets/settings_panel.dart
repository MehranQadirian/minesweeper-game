import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/neo_theme.dart';
import '../../../../core/design/neo_widgets.dart';
import '../../application/settings.dart';
import '../../domain/game_config.dart';
import 'difficulty_selector.dart';

/// Difficulty, options and best times. Shown in the side panel on wide screens
/// and in a bottom sheet on narrow ones.
class SettingsPanel extends ConsumerWidget {
  const SettingsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final neo = context.neo;
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final best = ref.watch(bestTimesProvider);

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(bottom: NeoSpacing.sm),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: TextStyle(
            color: neo.textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        heading('Difficulty'),
        const DifficultySelector(),
        const SizedBox(height: NeoSpacing.lg),
        heading('Options'),
        NeoToggle(
          label: 'Question marks',
          value: settings.questionMarks,
          onChanged: notifier.setQuestionMarks,
        ),
        const SizedBox(height: NeoSpacing.sm),
        NeoToggle(
          label: 'Glass effect',
          value: settings.glass,
          onChanged: notifier.setGlass,
        ),
        const SizedBox(height: NeoSpacing.md),
        NeoSegmented<ThemeMode>(
          value: settings.themeMode,
          onChanged: notifier.setThemeMode,
          segments: const [
            NeoSegment(value: ThemeMode.system, label: 'System'),
            NeoSegment(value: ThemeMode.light, label: 'Light'),
            NeoSegment(value: ThemeMode.dark, label: 'Dark'),
          ],
        ),
        const SizedBox(height: NeoSpacing.lg),
        heading('Best times'),
        for (final d in [
          Difficulty.beginner,
          Difficulty.intermediate,
          Difficulty.expert,
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    difficultyLabel(d),
                    style: TextStyle(color: neo.textSecondary),
                  ),
                ),
                Text(
                  best[d] == null ? '—' : '${best[d]} s',
                  style: TextStyle(
                    color: neo.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        if (settings.difficulty == Difficulty.custom)
          Padding(
            padding: const EdgeInsets.only(top: NeoSpacing.sm),
            child: Text(
              'Custom boards: ${GameConfig.minSide}–${GameConfig.maxCols} wide, '
              '${GameConfig.minSide}–${GameConfig.maxRows} high. '
              'No best times for custom boards.',
              style: TextStyle(color: neo.textSecondary, fontSize: 12),
            ),
          ),
      ],
    );
  }
}
