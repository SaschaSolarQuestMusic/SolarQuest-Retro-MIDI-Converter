#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "$(uname -s)" != Darwin ]]; then echo "macOS mit Xcode erforderlich."; exit 1; fi
if ! xcodebuild -version >/dev/null 2>&1; then echo "Bitte Xcode installieren und einmal starten."; exit 1; fi
xcodebuild -project SolarQuestRetroMIDI.xcodeproj -scheme SolarQuestRetroMIDI \
  -configuration Release -destination 'platform=macOS' -derivedDataPath "$PWD/Build" \
  "ARCHS=$(uname -m)" ONLY_ACTIVE_ARCH=YES "RETRO_PREFIX=${RETRO_PREFIX:-}" build
app="$PWD/Build/Build/Products/Release/Solar@uest Retro MIDI Converter.app"
test -d "$app"
codesign --verify --strict "$app"
echo "Erstellt: $app"
if [[ "${SQ_HEADLESS:-0}" != 1 ]]; then open -R "$app"; fi
