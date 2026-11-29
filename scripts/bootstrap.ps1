# One-time setup for Windows (see bootstrap.sh).
Set-Location (Join-Path $PSScriptRoot '..')
flutter create --platforms=android,windows,linux --project-name neo_minesweeper --org dev.neominesweeper .
flutter pub get
Write-Host 'Done. Run: flutter run -d windows'
