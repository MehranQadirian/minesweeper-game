---
name: neomorphism-design-system
description: Use when adding or changing any visual component in this Minesweeper app. Defines Neomorphism (Soft UI) tokens, elevations, contrast rules and the shared widgets.
---
# Neomorphism design system (project-local)

- All colours/shadows live in `lib/core/design/neo_theme.dart` (`NeoTheme` ThemeExtension, light + dark). Read them with `context.neo`. Never hard-code colours in feature widgets.
- Light source is **top-left**: dark shadow bottom-right, highlight top-left. Do not mix directions.
- Elevations: `flat`, `raised`, `pressed` (inset, drawn with a gradient since `BoxShadow` has no inset), `floating` (panels/dialogs).
- Build UI from `NeoSurface`, `NeoButton`, `NeoSegmented`, `NeoToggle`, `NeoStepper`, `NeoDisplay` in `neo_widgets.dart`. Add new shared controls there.
- Legibility beats decoration: text/number colours keep >= 4.5:1 contrast on `surface`; focus is a visible 2px accent ring; touch targets >= 44dp (board cells >= 30dp on touch).
- Dense elements (board cells) use `shadowScale` < 1 to limit blur cost; avoid large blur radii on mobile.
- Animations: <= 200ms (`NeoMotion`), never block input.
- Assets: draw glyphs with `CustomPainter` (original). Do not use Microsoft assets.
