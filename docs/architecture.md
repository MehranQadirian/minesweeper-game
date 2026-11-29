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
  `TimerDisplay`), `ResultBanner`, `MineBoard`/`MineCell`, `PauseOverlay`, `SettingsPanel`/`DifficultySelector`, `HelpDialog`.

`core/design` holds the design system. Dependencies: `flutter_riverpod` (state), `shared_preferences` (persistence). Nothing else.

Performance: cells select `(Cell, lost, exploded, over)` records, so a move rebuilds only changed cells; the timer
tick rebuilds only the timer display; cell shadows are scaled down.
