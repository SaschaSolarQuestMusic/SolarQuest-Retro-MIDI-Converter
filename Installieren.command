#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "$(uname -s)" != Darwin ]]; then echo "macOS mit Xcode erforderlich."; exit 1; fi
if ! xcodebuild -version >/dev/null 2>&1; then echo "Bitte Xcode installieren und einmal starten."; exit 1; fi
SQ_HEADLESS=1 /bin/bash Build.command
app="$PWD/Build/Build/Products/Release/Solar@uest Retro MIDI Converter.app"
test -d "$app"
codesign --verify --strict "$app"
echo "Erstellt: $app"
mkdir -p "$HOME/Applications"
stage="$(mktemp -d "$HOME/Applications/.SolarQuest.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
copy="$stage/Converter.app"
ditto "$app" "$copy"
export SQ_MANIFEST="$stage/libraries.json"
xcrun python3 Paket.py "$copy"
codesign --verify --deep --strict "$copy"
xcrun python3 Release/check.py "$copy" "$(uname -m)"
for format in sid mod; do
    "$copy/Contents/Resources/retro-engine" "DemoFiles/Solar_Test.$format" --info >/dev/null
done
if [[ "${1:-}" == "--check" ]]; then
    echo "Bundle checks passed"
    exit 0
fi
if [[ "${1:-}" == "--dmg" ]]; then
    disk="$stage/disk"
    mkdir "$disk"
    mv "$copy" "$disk/Solar@uest Retro MIDI Converter Beta 2.app"
    cp COPYING LICENSE.md "$disk/"
    if [[ "${SQ_PUBLIC:-0}" == 1 ]]; then
        python3 Release/sources.py "$SQ_MANIFEST" "$disk/Sources"
    fi
    ln -s /Applications "$disk/Applications"
    image="$PWD/Build/SolarQuest-3.0-beta.2-$(uname -m)-$(date +%Y%m%d-%H%M%S).dmg"
    hdiutil create -volname "SolarQuest 3 Beta 2" -srcfolder "$disk" -format UDZO "$image"
    hdiutil verify "$image"
    echo "$image"
    exit 0
fi
base="$HOME/Applications/Solar@uest Retro MIDI Converter 3.0 Beta 2"
dest="$base.app"
i=1
while [[ -e "$dest" || -L "$dest" ]]; do
    i=$((i+1))
    dest="$base ($i).app"
done
mv "$copy" "$dest"
echo "Installiert in $dest"
open -R "$dest"
open -n "$dest"
