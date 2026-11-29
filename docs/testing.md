# Testing strategy

| Layer | File | Notes |
|---|---|---|
| Engine | `test/domain/minesweeper_engine_test.dart` | seeded; boundaries, first-click safety over 200 seeds, flood (200×200), flags, chording, win/loss, terminal states, restart |
| Controller | `test/application/game_controller_test.dart` | timer via fake clock, pause, restart, settings + best-time persistence |
| Widget | `test/widget_test.dart` | tap/right-click/long-press, keyboard, shortcuts, pause, loss banner, semantics labels, wide/narrow layouts |
| Integration | `integration_test/app_test.dart` | reveal → flag → restart on a real device/desktop |

Status: the 33 engine tests were run (against a minimal test shim, on Dart 3.14) and pass. The controller, widget and integration
tests have **not** been executed. No golden tests are included. Accessibility is covered by semantics-label tests only; no screen-reader run.
