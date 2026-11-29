# Game rules and interaction mapping

* Presets: Beginner 9×9/10, Intermediate 16×16/40, Expert 30×16/99. Custom: 8–30 wide, 8–24 high, 1…(w-1)(h-1) mines.
* First click: never a mine; its neighbours are mine-free too (opening guaranteed) unless the board is too dense, then only the clicked cell is safe.
* Zero cells flood-reveal iteratively. Flags block the flood.
* Flag cycle: none → flag → (question if enabled) → none. Counter = mines − flags (may go negative).
* Chording: on a revealed number whose adjacent flags equal the number, reveal remaining neighbours; a wrong flag can lose.
* Loss: mine exploded (red), other mines shown, wrong flags shown crossed. Win: all safe cells revealed, mines auto-flagged.
* After win/loss no action changes the board. New game via face button, F2 or Ctrl+N.
* Timer starts on first reveal, stops on win/loss/pause, caps at 999. Best times per preset are stored.

| Action | Mouse | Touch | Keyboard |
|---|---|---|---|
| Reveal | left click | tap | Space / Enter |
| Flag | right click | long press (350 ms) | F |
| Chord | click number, middle, left+right | tap number | C / Space on number |
| Pause | button | button, Android back | P |
