# Build and release

Prerequisites: Flutter ≥ 3.27. Run `./scripts/bootstrap.sh` once (generates `android/`, `windows/`, `linux/`).

* Windows (on Windows, Visual Studio "Desktop development with C++"): `flutter build windows` → `build/windows/x64/runner/Release/`.
* Linux (clang, cmake, ninja, pkg-config, libgtk-3-dev): `flutter build linux` → `build/linux/x64/release/bundle/`.
* Android (Android SDK): `flutter build apk --release` or `flutter build appbundle`. Create a keystore and configure signing in `android/app/build.gradle` for release.
* Set app id/label in the generated runner files (default `dev.neominesweeper.neo_minesweeper`).

**Verified in the authoring environment: none.** The sandbox had no Flutter SDK or Android SDK and could not reach the Flutter download host.
