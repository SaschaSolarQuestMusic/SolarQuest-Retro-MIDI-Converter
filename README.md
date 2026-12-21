<img src="App/Icon.png" width="116" align="right" alt="SolarQuest pixel notes">

# Solar@uest Retro MIDI Converter

**3.0.0-beta.1 · macOS 15+ · Source preview**

Turn a Commodore 64 SID voice or an Amiga tracker channel into an editable MIDI part. Audition the original playback, inspect the piano roll and export separate WAV files for your DAW.

[Deutsch](docs/Deutsch.md) · [English guide](docs/English.md) · [Changes](CHANGELOG.md) · [Licence](LICENSE.md)

### Try a 10-second conversion

1. Build on a Mac with Xcode and native libraries using the [setup guide](docs/English.md).
2. Open [Solar_Test.sid](DemoFiles/Solar_Test.sid), disable automatic duration, set 10 seconds and click **Analyse**.
3. Solo one voice to listen. Check only that voice for **Export MIDI**. Use **Export WAV** to compare the sound in your session.

| Source | How it works | What to check |
| --- | --- | --- |
| PSID / RSID | Emulates playback and follows SID register changes | Rapid arpeggios, noise and gate timing can be ambiguous. Some files need your own ROMs. |
| MOD / XM / S3M / IT and more | Reads tracker playback and patterns via libopenmpt | Effects, channel reuse and sampled chords may differ in MIDI. |

MIDI contains performance data. Use WAV when the original timbre matters. The included examples are synthetic. No commercial tracks or system ROMs are shipped.

### Build status

The portable C++ tempo and SID trace tests passed on Linux. macOS build, playback, packaged libraries, Intel and Apple Silicon runs are pending. This preview ships source only. The main controls follow German or English language preferences. Some diagnostics and labels remain German.

### Contribute

Try the supplied examples first. Open an issue with your macOS version, CPU, build log or exact steps and expected result. Remove personal paths and never attach ROMs or music without permission. See [testing](docs/Testing.md).

Concept and musical direction by **Solar@uest Music**. Developed with assistance from ChatGPT. GPL-2.0-or-later.
