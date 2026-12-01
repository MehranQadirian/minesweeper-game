# CLAUDE.md — Neo Minesweeper

Flutter Minesweeper (Windows XP inspired, Neomorphism UI) for Windows, Linux, Android.

## Architecture
```
lib/core/design/            NeoTheme tokens + shared widgets (NeoSurface, NeoButton, ...)
lib/features/minesweeper/
  domain/                   Pure Dart engine: Cell, GameConfig, GameState, MinesweeperEngine
  application/              Riverpod: GameController (board+timer), Settings, BestTimes
  presentation/             GameScreen + widgets/ (MineBoard, BoardPainter, GameHeader, ...)
```
Rules: domain has no Flutter imports; the board is ONE CustomPainter (`BoardPainter`: cached cell sprites, visible-cells-only, flat level of detail when zoomed out), never a widget per cell; state is immutable;
rebuilds are isolated with `select`; the timer is owned by `GameController`.

## Commands
```
./scripts/bootstrap.sh        # once: generate android/windows/linux runners
dart format .
flutter analyze
flutter test                  # unit + widget tests
flutter test integration_test -d <device>
flutter build windows | linux | apk
```

## Skills (`.claude/skills/`)
Imported (Flutter team, BSD-3, inspected, no scripts): flutter-apply-architecture-best-practices,
flutter-build-responsive-layout, flutter-add-widget-test, flutter-add-integration-test,
dart-add-unit-test, dart-run-static-analysis.
Project-local: neomorphism-design-system, minesweeper-engine-rules, minesweeper-interaction-ux,
component-based-flutter, desktop-interaction, cross-platform-qa.
Use the relevant skill before changing that area (e.g. read `minesweeper-engine-rules` before editing the engine).

## Workflow
1. Change domain code -> add/adjust engine test first.
2. `dart format .`, `flutter analyze`, `flutter test` after each change.
3. Keep shared styling in `core/design`; no hard-coded colours in features.
4. Never claim a build or test run that was not actually executed.
