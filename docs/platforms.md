# Platforms

* **Windows / Linux** – mouse (left/right/middle), hover + cursor, keyboard play, shortcuts, resizable window.
  Layout switches at 840 dp width. Linux needs the standard Flutter GTK toolchain.
* **Android** – touch-first: tap/long-press with haptic, cells ≥ 30 dp, safe areas, portrait + landscape (orientation not locked),
  back button pauses a running game, backgrounding pauses. Large boards use pinch/drag.
* Pausing happens on `AppLifecycleState.paused/hidden`. Plain window focus loss does not pause.
* Not tested here: any real device or desktop window (no Flutter SDK was available when the code was written).
