#!/usr/bin/env bash
# One-time setup: generates the Windows/Linux/Android runner folders that are
# not part of this source drop, then fetches packages. Existing files
# (lib/, test/, pubspec.yaml) are left untouched.
set -euo pipefail
cd "$(dirname "$0")/.."
flutter create --platforms=android,windows,linux --project-name neo_minesweeper --org dev.neominesweeper .
flutter pub get
echo "Done. Run: flutter run -d linux|windows|<android-device>"
