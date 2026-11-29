---
name: cross-platform-qa
description: Use when running, extending or reporting on tests and builds for Windows, Linux and Android.
---
# Cross-platform QA

- Engine tests: `test/domain` (seeded, deterministic). Controller tests: `test/application`. Widget tests: `test/widget_test.dart`. Integration: `integration_test/`.
- Commands: `dart format .`, `flutter analyze`, `flutter test`, `flutter test integration_test -d <device>`.
- Builds: `flutter build windows` (Windows host), `flutter build linux` (Linux host + GTK deps), `flutter build apk` (Android SDK). Only report a build as verified if it actually ran successfully on this machine.
- Add a regression test for every bug. Use seeds and `fromMines` layouts.
- Manual checklist: resize window, right click, chord, keyboard play, rotate Android device, background/foreground the app, system dark mode.
