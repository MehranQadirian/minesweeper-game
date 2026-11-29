---
name: neomorphism-design-system
description: Use when adding or changing any visual component in this Minesweeper app. Defines Neomorphism (Soft UI) tokens, elevations, contrast rules and the shared widgets.
---
# Neomorphism design system (project-local)

- All colours/shadows live in `lib/core/design/neo_theme.dart` (`NeoTheme` ThemeExtension, light + dark). Read them with `context.neo`. Never hard-code colours in feature widgets.
- Light source is **top-left**: dark shadow bottom-right, highlight top-left. Do not mix directions.
- Elevations: `flat`, `raised`, `pressed` (real inner shadows via `_InsetPainter`, since `BoxShadow` has no inset; darker `insetFill`), `floating` (panels/dialogs). Raised <-> inset animates; never ambiguous.
- No pure white/black; keep highlight/shadow close to the surface (eye comfort).
- Build UI from `NeoSurface`, `NeoButton`, `NeoSegmented`, `NeoToggle`, `NeoStepper`, `NeoDisplay` in `neo_widgets.dart`. Add new shared controls there.
- Legibility beats decoration: text/number colours keep >= 4.5:1 contrast on `surface`; focus is a visible 2px accent ring; touch targets >= 48dp (board cells 48dp at 100 % zoom on touch).
- Dense elements (board cells) use `shadowScale` < 1 to limit blur cost; avoid large blur radii on mobile.
- Animations: <= 240ms (`NeoMotion`), never block input, disabled under OS reduce-motion (`NeoMotion.adapt`).
- Assets: draw glyphs with `CustomPainter` (original). Do not use Microsoft assets.
