#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
prefix="${RETRO_PREFIX:?missing private prefix}"
root="$prefix/../work"
mkdir -p "$prefix" "$root" "$prefix/sources"
export MACOSX_DEPLOYMENT_TARGET=15.0
export CC=/usr/bin/clang CXX=/usr/bin/clang++
export CFLAGS="-O2" CXXFLAGS="-O2" LDFLAGS="-Wl,-headerpad_max_install_names"
export PKG_CONFIG_LIBDIR="$prefix/lib/pkgconfig" PKG_CONFIG_PATH=""
export LC_ALL=C
unset CPATH LIBRARY_PATH CPLUS_INCLUDE_PATH C_INCLUDE_PATH CPPFLAGS
fetch() {
    local file="$1" digest="$2" url
    shift 2
    for url in "$@"; do
        if curl --proto '=https' --proto-redir '=https' -fsSL --retry 3 --connect-timeout 25 --max-time 180 "$url" -o "$file.part" &&
           [[ "$(shasum -a 256 "$file.part" | cut -d ' ' -f1)" == "$digest" ]]; then
            mv "$file.part" "$file"
            return 0
        fi
    done
    echo "::error::Failed download or checksum for $file" >&2
    return 1
}
if command -v pkg-config >/dev/null; then
    export PKG_CONFIG="$(command -v pkg-config)"
else
    fetch "$root/pkgconf.tar.xz" d0cd841bc8e55b9da888106c00dc256d05b7d1d8e5a46f4be4eb4c5125bd2dc4 https://distfiles.ariadne.space/pkgconf/pkgconf-3.0.11.tar.xz
    mkdir -p "$root/tool"
    tar -xf "$root/pkgconf.tar.xz" -C "$root/tool" --strip-components 1
    (cd "$root/tool"; ./configure --prefix="$root/tools" --disable-shared; make -j 3; make install)
    export PKG_CONFIG="$root/tools/bin/pkgconf"
fi
export PATH="/usr/bin:/bin:/usr/sbin:/sbin"
if [[ "$PKG_CONFIG" == "$root/tools/bin/pkgconf" ]]; then ln -sf pkgconf "$root/tools/bin/pkg-config"; export PATH="$root/tools/bin:$PATH"; fi
# Keep pkg-config isolated from Homebrew, but expose the SDK's system zlib.
export SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"
test -n "$SDKROOT" && test -r "$SDKROOT/usr/include/zlib.h" || {
    echo "::error::macOS SDK zlib.h missing in $SDKROOT"; exit 1
}
mkdir -p "$PKG_CONFIG_LIBDIR"
cat > "$root/check-z.c" <<'C'
#include <stdio.h>
#include <zlib.h>
int main(void) {
    if (!zlibVersion() || zlibVersion()[0] != ZLIB_VERSION[0]) return 1;
    puts(ZLIB_VERSION);
    return 0;
}
C
"$CC" -isysroot "$SDKROOT" "$root/check-z.c" -lz -o "$root/check-z"
zver=$("$root/check-z")
cat > "$PKG_CONFIG_LIBDIR/zlib.pc" <<PC
Name: zlib
Description: System compression library from the macOS SDK
Version: $zver
Libs: -lz
Cflags:
PC
test "$("$PKG_CONFIG" --modversion zlib)" = "$zver"
zflags=$("$PKG_CONFIG" --libs zlib)
test "$zflags" = "-lz" || [[ "$zflags" =~ ^-lz[[:space:]]+$ ]]
"$CC" -isysroot "$SDKROOT" "$root/check-z.c" $zflags -o "$root/check-z-pkg"
"$root/check-z-pkg"
echo "SDK zlib $zver verified on $(uname -m)"
while read -r name version license sha url <&3; do
    echo "::group::Build $name $version on $(uname -m)"
    archive="$prefix/sources/${url##*/}"
    fetch "$archive" "$sha" "$url" "https://distfiles.macports.org/$name/${url##*/}"
    mkdir -p "$root/$name"
    tar -xf "$archive" -C "$root/$name" --strip-components 1
    (
        cd "$root/$name"
        args=("--prefix=$prefix")
        if [[ "$name" == libsidplayfp ]]; then
            # Engine/sid.cpp uses SIDLiteBuilder. Do not probe for physical SID devices.
            args+=(--without-usbsid --without-exsid)
        elif [[ "$name" == libopenmpt ]]; then
            args+=(--disable-openmpt123 --disable-examples --disable-tests --without-portaudio --without-sndfile --without-mpg123 --without-vorbis --without-vorbisfile --without-ogg --without-flac --without-portaudiocpp)
        fi
        ./configure "${args[@]}" </dev/null
        make -j 3 </dev/null
        make install </dev/null
    )
    if [[ "$name" == libsidplayfp ]]; then
        test -s "$prefix/include/sidplayfp/builders/sidlite.h" || {
            echo "::error::Required SIDLite header missing"; exit 1
        }
        deps=$(otool -L "$prefix/lib/$name.dylib")
        if grep -Eiq '/lib(usb[-.]|exsid|ftdi)' <<<"$deps"; then
            echo "::error::Unexpected hardware SID dependency: $deps"; exit 1
        fi
        echo "SIDLite available. No direct USB driver dependency."
    fi
    test -s "$prefix/lib/$name.dylib"
    lipo "$prefix/lib/$name.dylib" -verify_arch "$(uname -m)"
    otool -L "$prefix/lib/$name.dylib"
    echo "::endgroup::"
done 3< Release/libraries.tsv
