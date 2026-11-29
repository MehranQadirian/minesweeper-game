---
name: minesweeper-interaction-ux
description: Use when changing input handling, feedback, pause, help or accessibility of the Minesweeper UI.
---
# Interaction UX

- Mouse: left = reveal (chord on a revealed number), right = flag, middle or left+right = chord.
- Touch: tap = reveal (chord on number), long press (350ms) = flag + haptic. Movement beyond touch slop cancels the long press so pan/zoom works.
- Input is handled by a `Listener` in `MineCell` (not competing gesture recognisers) so tap and long press can never both fire.
- Keyboard: arrows, Space/Enter, F (flag), C (chord), F2 or Ctrl+N (new game), P (pause). The board owns one `FocusNode`; the cursor is `boardCursorProvider`.
- Result is an inline `ResultBanner` (live region), not a blocking dialog. Help dialog appears once on first run and via "?".
- Pause hides the board. Android back pauses a running game first; the app pauses when backgrounded.
- Semantics: every cell has "Row r, column c, <state>" with tap/long-press actions; counters have labels.
