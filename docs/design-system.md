# Design system

Tokens: `lib/core/design/neo_theme.dart`. Light source top-left.

| Token | Light | Dark |
|---|---|---|
| surface | #E0E5EC | #2B3038 |
| highlight / shadow | #FFFFFF / #A3B1C6 | #3A414C / #1B1E23 |
| text primary / secondary | #263040 / #4A5568 | #E8ECF2 / #B4BDCB |
| accent / danger / success | #2B5BD7 / #C62828 / #1B7F3A | #7FA4FF / #FF7A7A / #6FD08C |

Elevations: flat, raised, pressed (gradient inset), floating. Spacing 4/8/16/24/32, radii 8/14/22, motion 110/200 ms.
Number colours 1–8 are chosen for readability on the surface (not the classic palette exactly).

Components: `NeoSurface`, `NeoButton` (hover/focus/pressed, min 44 dp), `NeoSegmented`, `NeoToggle`, `NeoStepper`, `NeoDisplay`;
game: `MineCell`, `MineBoard`, `GameHeader`, `ResultBanner`, `PauseOverlay`, `HelpDialog`, `SettingsPanel`.
Mine/flag glyphs are original `CustomPainter` drawings. Contrast values were chosen by design but not measured with a tool.
