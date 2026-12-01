# Design system

Tokens: `lib/core/design/neo_theme.dart`. Light source top-left.

| Token | Light | Dark |
|---|---|---|
| surface | #DDE2EA | #2A2F38 |
| highlight / shadow | #F1F4F9 / #ABB5C5 | #3A414D / #181B20 |
| inset fill (pushed-in) | #CBD2DD | #1D2128 |
| text primary / secondary | #1E2633 / #445064 | #EEF1F6 / #B7C0CE |
| accent / danger / success | #2250C8 / #A61E17 / #146C32 | #8BAEFF / #FF8A84 / #78D894 |

Eye comfort: no pure white or black anywhere; highlight and shadow are only a few steps from the surface.
Measured WCAG contrast (script): text >= 11:1, secondary text >= 6:1, accent/success/danger >= 4.9:1,
digits 1-8 >= 4.7:1 on the inset fill.

Depth language (never ambiguous): hidden = raised + convex gradient; pressed = half pushed in;
flagged = raised + red tint; question = raised + blue tint; revealed = deeply inset (darker fill + inner shadows).
Inset is drawn with a real inner-shadow painter (dark top-left, light bottom-right).

Motion: raised <-> inset animates (120 ms), buttons squash on press, glyphs pop in (flag springs), banner scales in,
zoom buttons animate (240 ms). All motion is disabled when the OS "reduce motion" setting is on.

Components: `NeoSurface`, `NeoButton` (hover/focus/pressed, min 48 dp), `NeoSegmented`, `NeoToggle`, `NeoStepper`, `NeoDisplay`;
game: `BoardPainter` (draws every cell on one canvas), `MineBoard` (all pointer input), `GameHeader`, `ResultBanner`, `PauseOverlay`, `HelpDialog`, `SettingsPanel`.
Mine/flag glyphs are original `CustomPainter` drawings.
