---
name: desktop-interaction
description: Use for Windows/Linux specific behaviour - mouse buttons, hover, cursor, keyboard shortcuts, resizing.
---
# Desktop interaction

- `MouseRegion` for hover and cursor (`click` on hidden cells); `Listener` for button identity (`kPrimaryMouseButton`, `kSecondaryMouseButton`, `kMiddleMouseButton`).
- Layout depends on window width (`LayoutBuilder`), never on platform. >= 840dp shows the side panel; smaller windows use a bottom sheet.
- Cells scale with the window (22-44dp). If the board cannot fit, `InteractiveViewer` provides pan/zoom.
- Shortcuts via `CallbackShortcuts` at screen level; board keys are handled in the board `Focus` and must return `ignored` for keys they do not use.
- Window minimise/hide pauses the game (`AppLifecycleState.hidden`/`paused`). Plain focus loss does not.
