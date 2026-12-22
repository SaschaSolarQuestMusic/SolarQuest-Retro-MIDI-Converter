<p align="center"><img src="App/Icon.png" width="96" alt="Solar@uest"></p>

<h1 align="center">Solar@uest Retro MIDI Converter</h1>

<p align="center"><strong>3.0 Beta 2 &nbsp; · &nbsp; macOS 15+ &nbsp; · &nbsp; C64 SID &amp; Amiga → MIDI / WAV</strong></p>

[Deutsch](#deutsch) · [English](#english) · [Screenshots](#screenshots) · [Release notes](https://github.com/SaschaSolarQuestMusic/SolarQuest-Retro-MIDI-Converter/releases/tag/v3.0.0-beta.2)

Bring eine C64-Basslinie oder einen Amiga-Tracker-Kanal als bearbeitbare MIDI-Spur in deine DAW. Exportiere die Originalwiedergabe als WAV zum direkten Vergleich.

Turn a C64 bass line or an Amiga tracker channel into an editable MIDI track. Export the original playback as WAV to compare it with your own instruments.

[![Download Intel DMG](docs/images/Intel.svg)](https://github.com/SaschaSolarQuestMusic/SolarQuest-Retro-MIDI-Converter/releases/download/v3.0.0-beta.2/SolarQuest-3.0.0-beta.2-Intel.dmg) [![Download Apple Silicon DMG](docs/images/Apple-Silicon.svg)](https://github.com/SaschaSolarQuestMusic/SolarQuest-Retro-MIDI-Converter/releases/download/v3.0.0-beta.2/SolarQuest-3.0.0-beta.2-Apple-Silicon.dmg)

[SHA-256 · Prüfsummen / Checksums](https://github.com/SaschaSolarQuestMusic/SolarQuest-Retro-MIDI-Converter/releases/download/v3.0.0-beta.2/SHA256SUMS.txt)

**Beta** · Lokal signiert, ohne Apple-Notarisierung. macOS kann den Start blockieren.<br>
Locally signed without Apple notarization. macOS may block the app.

![Ocean Loader 2 – SID playback with three voices, piano roll and peak meters](docs/images/sid-playback.png)

*Ocean Loader 2 · SID 6581 · 3 Stimmen / 3 voices · 114.98 BPM (geschätzt / estimated)*

## Deutsch

**Installation** · Öffne im Apple-Menü „Über diesen Mac“. Bei einem Intel-Prozessor wählst du **Intel**, bei einem M-Chip **Apple Silicon**. Du brauchst macOS 15 oder neuer. Öffne die passende DMG, ziehe die App in „Programme“ und wirf das Image aus. Für die fertige App brauchst du kein Xcode.

### Vom Retro-Stück zur MIDI-Spur

1. **Öffnen und analysieren.** Lade eine SID-Datei (PSID oder RSID) oder ein Tracker-Modul wie MOD, XM, S3M oder IT. Bei SID kannst du den Subsong und das Chipmodell 6581 oder 8580 wählen.
2. **Hören und auswählen.** Mit **S** hörst du eine Stimme solo. **M** schaltet sie stumm. Die Häkchen bestimmen unabhängig davon, welche Spuren du als MIDI exportierst.
3. **In der Piano-Roll prüfen.** Klicke ins Taktlineal, um zu einer Stelle zu springen. Mit **+12** transponierst du die gewählte MIDI-Spur um eine Oktave. Die Originalaufnahme bleibt in ihrer Tonlage.
4. **In Logic Pro vergleichen.** Exportiere MIDI, weise der Spur einen Synthesizer zu und lege die WAV-Einzelspur an dieselbe Startposition. So hörst du, wie sich dein Sound vom Original unterscheidet.

**Grenzen der Beta** · Das SID-Tempo ist eine Schätzung. Schnelle Arpeggios, Rauschen und gesampelte Akkorde lassen sich nicht immer eindeutig in Noten auflösen. Bei Modulen mit komprimierten Samples kann die Wiedergabe abweichen. Manche SID-Dateien erfordern eigene ROMs.

[Deutsche Anleitung](docs/Deutsch.md) · [Technische Details](docs/Details-DE.md) · [Fehler melden](https://github.com/SaschaSolarQuestMusic/SolarQuest-Retro-MIDI-Converter/issues)

## English

**Installation** · Choose About This Mac from the Apple menu. Select **Intel** for an Intel processor or **Apple Silicon** for an M-series chip. Requires macOS 15 or later. Open the DMG, drag the app into Applications and eject the disk image. The packaged app runs without Xcode.

### From retro music to a MIDI track

1. **Open and analyse.** Load a SID file (PSID or RSID) or a tracker module such as MOD, XM, S3M or IT. For SID, choose a subsong and the 6581 or 8580 chip model.
2. **Listen and select.** Use **S** to solo a voice and **M** to mute it. The checkboxes select tracks for MIDI export independently of what you hear.
3. **Inspect the piano roll.** Click the bar ruler to jump to a passage. Use **+12** to transpose the selected MIDI track up an octave. Original playback stays at its recorded pitch.
4. **Compare in your DAW.** Export MIDI, assign a synth and line up the WAV stem at the same starting point. Switch between them to compare your sound with the original.

**Beta limitations** · SID tempo is estimated. Fast arpeggios, noise and sampled chords can be ambiguous. Modules with compressed samples may sound different because optional external codecs are omitted. Some SID files require your own ROMs. Some labels and diagnostics remain in German.

[English guide](docs/English.md) · [Testing](docs/Testing.md) · [Report an issue](https://github.com/SaschaSolarQuestMusic/SolarQuest-Retro-MIDI-Converter/issues)

## Screenshots

### C64 · Ocean Loader 2

Die Analyse erkennt 4.347 Noten. In den ersten vier Takten spielt nur die rote Stimme. Das erste Bild oben zeigt, wie die zweite Stimme einsetzt.

The analysis detects 4,347 notes. Only the red voice plays in the first four bars. The playback view at the top shows the second voice joining in.

![SID analysis at bar 1 with three separate piano rolls](docs/images/sid-analysis.png)

### Amiga · Oktalyzer

Vier farbige Kanäle und ein Stereo-Pegel für den Mix. Bei Tracker-Tempo 125 und Speed 9 zeigt die App 83,33 BPM für das MIDI-Raster an.

Four colour-coded channels and a stereo meter for the mix. At tracker tempo 125 and speed 9, the MIDI grid runs at 83.33 BPM.

![Oktalyzer playback with four tracker channels and stereo meters](docs/images/amiga-oktalyzer.png)

## Demo & Feedback

[Solar_Test.sid](DemoFiles/Solar_Test.sid) · [Solar_Test.mod](DemoFiles/Solar_Test.mod) · [Solar_Test.xm](DemoFiles/Solar_Test.xm)

Die Demos sind synthetisch. Die abgebildeten Musikstücke und System-ROMs sind nicht enthalten. Bitte nenne bei Fehlern macOS-Version, Chip und Schritte zum Nachstellen. Entferne persönliche Pfade aus Protokollen.

The demos are synthetic. The music shown above and system ROMs are not included. Please report your macOS version, CPU, steps and expected result. Remove personal paths and share only files you have permission to distribute.

[Changelog](CHANGELOG.md) · [GPL-2.0-or-later](LICENSE.md)

---

<h2 align="center">Solar@uest Retro MIDI Converter</h2>

<p align="center"><em>From Retro Sound to Modern Music Production</em></p>

<p align="center"><strong>Concept, Musical Direction &amp; Product Design</strong><br>
Sascha Albert Kiddulat – Solar@uest Music</p>

<p align="center"><strong>Software Development &amp; Technical Implementation</strong><br>
Developed with ChatGPT (Noesis)</p>

<p align="center"><strong>Testing &amp; Musical Evaluation</strong><br>
Solar@uest Music</p>

<p align="center">Hamburg, Germany · 2026</p>

<p align="center">❤️ ☮️ 🕉️<br><em>Love, Peace &amp; Unity</em></p>
