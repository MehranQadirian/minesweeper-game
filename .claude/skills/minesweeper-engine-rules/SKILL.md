---
name: minesweeper-engine-rules
description: Use when touching the game rules in lib/features/minesweeper/domain. Documents engine invariants, first-click policy, chording and terminal-state behaviour.
---
# Minesweeper engine rules

- The engine is **pure Dart** (no Flutter imports) and **immutable**: every call returns a new `GameState`, or the *same instance* when the action is invalid/no-op (callers use `identical`).
- Status machine: `ready -> playing -> won | lost`. `won`/`lost` are terminal; reveal/flag/chord must return the same state.
- Mines are placed lazily on the first reveal. The first cell and its neighbours are mine-free; if the mine count makes that impossible, only the first cell is safe.
- Flood reveal is iterative (explicit stack). Flagged cells block the flood; question-marked cells are revealed and unmarked.
- Chording: only on a revealed number with flags == number; reveals unflagged hidden neighbours; a wrong flag can detonate a mine -> `lost`.
- Loss: exploded mine revealed (`explodedIndex`), other unflagged mines revealed, flags kept (wrong flags render as incorrect). Win: all mines auto-flagged, `flags == mines`.
- `minesLeft = mines - flags` and may be negative.
- Randomness is injected (`MinesweeperEngine(random: Random(seed))`); tests use seeds or `GameState.fromMines`.
- Every rule change needs a test in `test/domain/minesweeper_engine_test.dart`.
