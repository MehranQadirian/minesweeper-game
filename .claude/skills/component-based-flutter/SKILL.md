---
name: component-based-flutter
description: Use when adding Flutter widgets/state to this project. Feature-first layout, Riverpod conventions and rebuild isolation.
---
# Component-based Flutter conventions

- Layout: `lib/core/design` (shared design system), `lib/features/minesweeper/{domain,application,presentation}`.
- Domain has no Flutter imports. Application = Riverpod `Notifier`s. Presentation = small widgets with narrow APIs.
- The board is drawn by one `BoardPainter` (cached `ui.Picture` sprite per cell look, only visible cells, flat LOD when zoomed out). Do not go back to a widget per cell: cost must not grow with board size.
- Isolate rebuilds with `ref.watch(provider.select(...))`; cells select a record `(Cell, lost, exploded, over)` so unrelated updates do not rebuild them.
- Timers live in the controller and are cancelled in `ref.onDispose` and on pause/terminal states.
- Prefer `const`, no work in `build`, no TODO stubs. Run `dart format`, `flutter analyze`, `flutter test` before finishing.
- Complements imported skills: flutter-apply-architecture-best-practices, flutter-build-responsive-layout.
