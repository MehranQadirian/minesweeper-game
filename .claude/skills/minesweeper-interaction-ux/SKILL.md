---
name: minesweeper-interaction-ux
description: Use when changing input handling, feedback, pause, help or accessibility of the Minesweeper UI.
---
# Interaction UX

- Mouse: left = reveal (chord on a revealed number), right = flag, middle or left+right = chord.
- Touch: tap = reveal (chord on number), long press (450ms, a ring fills on the cell) = flag + haptic. Flag mode (toolbar button) swaps the two so flagging never depends on press timing.
- Input is handled by ONE `Listener` in `MineBoard` that maps positions to cells (BoardPainter only draws). A second finger or movement beyond touch slop cancels the press, so pinch/pan never reveals a cell.
- Zoom/pan: `InteractiveViewer` + `BoardZoom` in game_screen.dart; pinch, wheel, drag, and toolbar buttons (zoom in/out/fit). Cell size at 100 % is 48 dp on touch.
- Keyboard: arrows, Space/Enter, F (flag), C (chord), F2 or Ctrl+N (new game), P (pause). The board owns one `FocusNode`; the cursor is `boardCursorProvider`.
- Result is an inline `ResultBanner` (live region), not a blocking dialog. Help dialog appears once on first run and via "?".
- Pause hides the board. Android back pauses a running game first; the app pauses when backgrounded.
- Semantics: every cell has "Row r, column c, <state>" with tap/long-press actions; counters have labels.
