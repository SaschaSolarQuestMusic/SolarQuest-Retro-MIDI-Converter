Solar@uest Retro MIDI Converter – original project source code offered under
GNU GPL version 2 or (at your option) any later version. See COPYING.
No warranty; see the license.

Optional external dependency: libxmp (LGPL-2.1-or-later), https://github.com/libxmp/libxmp .
Third-party dependencies (not bundled): libopenmpt (BSD-style license),
libsidplayfp (GPL-2.0-or-later). Install them separately from their upstream
or Homebrew distribution. This project contains only the original adapter
and small ABI declarations, not the third-party library source or binaries.
No proprietary C64 ROM images or commercial music are included.
The demo files are original synthetic test fixtures, not existing songs.

Upstream: https://lib.openmpt.org/ and https://github.com/libsidplayfp/libsidplayfp

The source archive excludes the external binaries. The local packaging
script copies installed shared libraries into a local build. Before
redistributing that build, review docs/Testing.md and all dependency
licences, including transitive dependencies.
