# Validation before binary release

Run Tests/Test.command with Xcode and all three libraries installed. Run /bin/bash Installieren.command --check to package and check demo recognition without opening the GUI. Run DMG.command separately. Record the OS, CPU and library versions for each run.

- [ ] Native Intel build, playback and data export
- [ ] Native Apple Silicon build, playback and data export
- [ ] Verify the app icon in Finder, German and English controls and long filenames.
- [ ] On a clean Mac without Homebrew, launch from Applications and export SID and MOD MIDI and WAV. Check embedded library paths with otool -L.
- [ ] Compare MIDI tempo, pitch bends and stem alignment in Logic. Check the SID demo with each chip model.
- [ ] Capture real screenshots of the supplied demos with private file paths hidden.
- [ ] Inventory all embedded and transitive libraries, include notices and make exact corresponding sources and build scripts available as required. Verify redistribution rights before uploading any binary.
- [ ] Complete Developer ID signing, notarization and clean-machine verification before distributing a production DMG.

The local disk image is for testing. The source preview contains no compiled third-party libraries.
