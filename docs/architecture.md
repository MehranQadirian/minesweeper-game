# Architecture

Feature-first, three layers inside `lib/features/minesweeper`:

* **domain** – `MinesweeperEngine` is a pure, immutable rules engine. `reveal`, `toggleMark`, `chord`
  return a new `GameState` (or the identical instance for no-ops). Randomness is injected.
* **application** – Riverpod `Notifier`s:
  * `GameController` owns `GameSession` (board, elapsed seconds, paused, newBest) and the periodic timer.
    It watches the selected `GameConfig`, so changing difficulty rebuilds into a new game.
  * `SettingsController` / `BestTimesController` persist to `shared_preferences`.
  * `boardCursorProvider` is the keyboard cursor.
* **presentation** – `GameScreen` (adaptive shell) composes `GameHeader` (`MineCounter`, `GameFaceButton`,
  `TimerDisplay`), `ResultBanner`, `MineBoard` (input + animation state) / `BoardPainter` (canvas rendering), `PauseOverlay`, `SettingsPanel`/`DifficultySelector`, `HelpDialog`.

`core/design` holds the design system. Dependencies: `flutter_riverpod` (state), `shared_preferences` (persistence). Nothing else.

Performance: cells select `(Cell, lost, exploded, over)` records, so a move rebuilds only changed cells; the timer
tick rebuilds only the timer display; cell shadows are scaled down.

## Rendering performance
- `BoardPainter` records each cell look once into a `ui.Picture` (`CellArt`) and replays it with `drawPicture`.
- Only cells inside the viewport (+3 cells margin) are drawn; `ViewWindow` derives this from the zoom transform.
  The painter repaints only when that set (or the level of detail) changes, so small pans just move the cached layer.
- Level of detail: when a cell is < 20 device px it is drawn as a flat rectangle.
- Only animating / pressed / hovered cells use the uncached path. Animations run on one `Ticker` that stops when idle.
- No blur filters or opacity layers per cell.
- Accessibility: per-cell semantics via `CustomPainter.semanticsBuilder` (built only when a screen reader is on, skipped above 3000 cells).
