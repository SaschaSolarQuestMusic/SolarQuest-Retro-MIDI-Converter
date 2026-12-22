# Solar@uest Retro MIDI Converter für macOS

[Projektseite](../README.md) · [Technische Details zur Basis 2.7](Details-DE.md)

## Aus dem Quellcode bauen

Für die fertige App genügt die [passende DMG](../README.md#deutsch). Die folgenden Schritte brauchst du nur zum Selbstbauen.

Die Beta enthält den Quellcode. Du brauchst macOS 15 oder neuer, Xcode mit dem macOS-15-SDK oder neuer sowie Python 3. Starte Xcode einmal. Erforderlich sind libopenmpt ab 0.7 und libsidplayfp 3.x mit SIDLite. libxmp ist optional. Wenn Bibliotheken fehlen, kannst du sie mit Homebrew installieren.

    brew install libopenmpt libsidplayfp libxmp

Entpacke das gesamte Projekt und öffne Installieren.command per Doppelklick. Alternativ im Terminal im Projektordner ausführen.

    /bin/bash Installieren.command

Nach erfolgreichem Bau und Prüfung öffnet sich die App im persönlichen Programme-Ordner (~/Applications). Zieh sie ins Dock. Vorhandene Apps bleiben erhalten. DMG.command erzeugt alternativ im Ordner Build ein lokales, nicht notarisiertes Image für die Architektur dieses Macs. Für die Weitergabe gelten die [Prüfpunkte](Testing.md).

## Erster Test mit einer SID-Datei

1. Öffne DemoFiles/Solar_Test.sid. Schalte „Dauer automatisch“ aus und stelle zehn Sekunden ein. Klicke auf „Analysieren“.
2. Drücke Play. Mit S hörst du eine Stimme solo. M schaltet sie stumm. Die Häkchen bestimmen unabhängig davon, welche MIDI-Spuren du exportierst.
3. Wähle eine Spur und vergleiche die Noten in der Piano-Roll mit der Wiedergabe. Die Tasten ±12 ändern nur die MIDI-Tonhöhe.
4. Exportiere MIDI und weise der Spur in Logic ein Softwareinstrument zu. Für den Klang der Emulation exportiere WAV. Setze alle WAV-Spuren an dieselbe Startposition.

## Amiga und Tempo

Öffne DemoFiles/Solar_Test.mod. Überprüfe beide aktiven Kanäle. Bei MIDI-Tempo 0 übernimmt die App unterstützte Tempowechsel. Bei SID wird der Puls geschätzt. Prüfe bei doppeltem oder halbem Tempo einen festen BPM-Wert und analysiere erneut. Ohne stabilen Puls dienen 125 BPM als Ersatz. „Hier ist 1“ verschiebt nur das sichtbare Raster. Importiere die Tempoereignisse zum Vergleich in ein leeres Logic-Projekt.

## Wenn etwas schiefgeht

Fehlt sidlite.h, prüfe die installierte Version von libsidplayfp und die SIDLite-Unterstützung. Bei Architekturfehlern müssen Bibliotheken und Xcode zur selben CPU passen. Melde bei Problemen den ersten Fehler ohne private Pfade. Manche RSID-Titel benötigen eigene ROMs. Teile keine ROMs oder fremde Musik im Fehlerbericht.
