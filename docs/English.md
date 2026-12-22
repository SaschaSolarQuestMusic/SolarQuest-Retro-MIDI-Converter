# From a retro file to a DAW session

[Home](../README.md) · [Deutsch](Deutsch.md)

## Build from source

For the packaged app, use the [DMG instructions](../README.md#english). The following tools are only required for a source build.

Use macOS 15 or later, full Xcode with the macOS 15 SDK or newer, and Python 3. Launch Xcode once to finish setup. Use libraries for the Mac's native architecture. The build looks under /opt/local, /usr/local and /opt/homebrew. It needs libopenmpt 0.7+ and libsidplayfp 3.x with the SIDLite builder header. libxmp adds optional tracker support.

With Homebrew, from Terminal in the extracted project directory, run the following if the libraries are missing.

    brew install libopenmpt libsidplayfp libxmp

Run the installer from that directory.

    /bin/bash Installieren.command

It builds a local app under ~/Applications and opens it after signature and demo checks. Existing versions keep their names. Drag the new app into the Dock. For an optional disk image, run DMG.command in the project instead. Look in Build for a native, locally signed, unnotarized DMG. See [distribution checks](Testing.md) before sharing any binaries.

## Listen and edit

Open DemoFiles/Solar_Test.mod. Play the module and use S or M for monitoring. Tick the desired tracks separately. Select an individual track to inspect notes and shift its MIDI pitch by an octave. The audio keeps the original pitch. Click the ruler to seek. Setting bar 1 changes the view only.

For SID, pick the subsong first. Try the 6581 and 8580 models if the filter colour seems wrong. Automatic duration may mistake a loop for the end. Disable it for a specific excerpt. Only use legally obtained ROMs where required.

## Check the export

Tempo 0 selects automatic mapping. SID tempo is inferred and can be half or double the intended rate. If the pulse is unreliable the fallback is 125 BPM. For a known tempo enter it and analyse again. In Logic, import tempo events into an empty test project if you want to follow the exported timing. Assign a software instrument and check bend range. For original sounds import WAV stems at the same start position.

## Troubleshooting

If the SIDLite header is missing, verify your libsidplayfp build includes sidplayfp/builders/sidlite.h. If a library has the wrong architecture, rebuild it for the CPU running Xcode. For build failures keep the first error from Terminal. Avoid sharing the full personal path.
