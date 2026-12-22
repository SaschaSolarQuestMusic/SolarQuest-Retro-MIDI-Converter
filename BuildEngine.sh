#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

output="${1:?Ausgabepfad fehlt}"

locate_library() {
    local prefix
    if [[ -n "${RETRO_PREFIX:-}" ]]; then
        prefix="$RETRO_PREFIX"
        if [[ -f "$prefix/lib/$1.dylib" && -f "$prefix/include/$2" ]]; then
            echo "$prefix"
            return
        fi
        echo "error: $1 not found in private prefix" >&2
        exit 1
    fi
    for prefix in /opt/local /usr/local /opt/homebrew "/opt/homebrew/opt/$1" "/usr/local/opt/$1"; do
        if [[ -n "$prefix" && -f "$prefix/lib/$1.dylib" && -f "$prefix/include/$2" ]]; then
            echo "$prefix"
            return
        fi
    done
    echo "error: $1 mit $2 fehlt. Siehe README.md." >&2
    exit 1
}
mpt=$(locate_library libopenmpt libopenmpt/libopenmpt_ext.h)
sid=$(locate_library libsidplayfp sidplayfp/builders/sidlite.h)
echo "Tracker $mpt · SID $sid"

extra=(-DRETRO_SID)
if xmp=$(locate_library libxmp xmp.h 2>/dev/null); then
    extra+=(-DRETRO_XMP "-I$xmp/include" "$xmp/lib/libxmp.dylib")
    echo "Zusatzplayer libxmp $xmp"
else
    echo "Optionales libxmp fehlt. Basisversion mit libopenmpt."
fi
mkdir -p "$(dirname "$output")"
arch="$(uname -m)"

xcrun --sdk macosx clang++ -std=c++17 -O2 \
    -Wl,-headerpad_max_install_names -arch "$arch" -mmacosx-version-min=15.0 \
    "${extra[@]}" \
    -I"$mpt/include" -I"$sid/include" \
    -Wl,-rpath,"$mpt/lib" \
    Engine/main.cpp Engine/tracker.cpp Engine/sid.cpp \
    "$mpt/lib/libopenmpt.dylib" "$sid/lib/libsidplayfp.dylib" -o "$output"

codesign --force --sign - "$output"

# Assemble the macOS icon in the build tree before Xcode signs the bundle.
if [[ "$(basename "$(dirname "$output")")" == Resources ]]; then
    cp App/Credits.html "$(dirname "$output")/Credits.html"
    work="$(mktemp -d)"
    trap 'rm -rf "$work"' EXIT
    icons="$work/SolarQuest.iconset"
    mkdir "$icons"
    for size in 16 32 128 256 512; do
        sips -z "$size" "$size" App/Icon.png --out "$icons/icon_${size}x${size}.png" >/dev/null
        n=$((2*size))
        sips -z "$n" "$n" App/Icon.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
    done
    iconutil -c icns "$icons" -o "$(dirname "$output")/SolarQuest.icns"
fi
