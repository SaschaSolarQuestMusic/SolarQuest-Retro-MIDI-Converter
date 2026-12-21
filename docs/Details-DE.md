# Solar@uest Retro MIDI Converter – 2.7

## 2.7 · Automatisches MIDI-Tempo

Öffne eine Datei und lass das Feld „MIDI-Tempo“ auf 0 (Auto). Links siehst du die Messung am Abspielkopf. Rechts steht das Tempo, das für das Grid und die MIDI-Tempospur an dieser Position gilt. Mit „Verlauf“ springst du zu den Analyseabschnitten. Die SID- und Tracker-Wiedergabe sowie die WAV-Dateien bleiben bei ihrer ursprünglichen Geschwindigkeit.

- **MIDI · AUTO** verwendet bei SID den ersten stabilen Puls auch für den Vorlauf. Danach bleibt bei unsicheren Abschnitten das letzte stabile Tempo erhalten. Abweichungen unter 0,10 BPM und einzelne Ausreißer zwischen ähnlichen stabilen Messungen werden geglättet. Das linke Messfeld kann deshalb vorübergehend abweichen. SID-Tempoänderungen beruhen auf Analysefenstern, nicht auf exakten Wechselzeitpunkten. Bei Trackern werden unterstützte Tempowechsel direkt aus dem Player übernommen.
- **MIDI · ERSATZ** bedeutet, dass es in der gesamten Analyse keinen zuverlässigen Wert zwischen 20 und 400 BPM gibt. Nur dann dienen 125 BPM als Hilfsraster. Die Schätzung kann prinzipiell auch halbes oder doppeltes Tempo ergeben.
- **MIDI · FEST** setzt ein einheitliches Projekttempo. „Messwert fixieren“ übernimmt den angezeigten Messwert auf zwei Nachkommastellen. Für frei gewählte Werte unter Konvertierung das MIDI-Tempo eingeben und „Analysieren“ drücken. „Zurück zu MIDI-Auto“ stellt den automatischen Verlauf wieder her.

Beim MIDI-Export enthält die erste Spur die Tempoereignisse. Damit das Raster in der DAW passt, müssen beim Import auch die Tempoereignisse übernommen werden. „Hier ist 1“ verschiebt weiterhin nur den sichtbaren Taktursprung. Die Noten werden nicht quantisiert. Die Zeitberechnung arbeitet mit 960 Ticks pro Viertel und dem gerundeten MIDI-Tempo in Mikrosekunden je Viertel.

Getestet wurden die C++-Engine mit und ohne libxmp, künstliche Pulsfolgen einschließlich 114,98 BPM, unsichere Abschnitte, manuelle Werte, Tempoereignisse und Notenzeiten in der MIDI-Datei. Der macOS-Build und der Logic-Import sind vor Ort zu prüfen.


## 2.6 · Seitenleiste für das Studio

In der Gesamtansicht stehen links unter den MIDI-Spuren die Pegelanzeigen, die Chipauswahl für SID, die BPM-Analyse und die Dauer mit Fortschrittsbalken. Die große Piano-Roll blendet die Seitenleiste aus. Die Konvertierungseinstellungen stehen weiterhin unter den Spuren.


**Songende** Bei offenem Ende zeigt die App „Analysiert bis“ und den Umfang der Vorschau. Die zehn Minuten der SID-Suche sind ein Limit. Bei vorhandener Songlengths.md5 wird für SID zuerst der Datenbankeintrag geprüft, sofern kein eigenes Ende gespeichert wurde. Die erweiterte Schleifensuche vergleicht bei langen Wiederholungen zusätzlich leicht versetzte Registerzustände. Die Erkennung bleibt eine Schätzung.

**Ende speichern** An der gewünschten Stelle pausieren und „Ende hier“ anklicken. Das funktioniert ab einer Sekunde. Die App speichert die Position lokal anhand von Dateiinhalt und Subsongnummer, analysiert neu und setzt die Wiedergabe an den Anfang zurück. Die Originaldatei bleibt unverändert. Bei automatischer Dauer hat der gespeicherte Punkt Vorrang. „Ende löschen“ entfernt die Markierung und startet die automatische Suche erneut. Bei einer manuellen Dauer greift der eingetragene Sekundenwert. Durch die Neuanalyse werden Solo, Mute und Spurhäkchen zurückgesetzt.

Die C++-Tests umfassen zusätzlich leicht versetzte Schleifen, die Begrenzung der Vorschau und WAV-Spuren auf 1,235 Sekunden sowie MIDI mit 114,98 BPM. Für die Bedienoberfläche und das Wiederöffnen gespeicherter Endpunkte steht der Mac-Praxistest aus.


## 2.5.1 · Grid direkt unter dem Player

Nach dem Öffnen einer Datei stehen die Spuren direkt unter Play und der Positionsanzeige. „Grid“ legt die Unterteilung fest. Taktlineal und Linien werden getrennt von den MIDI-Noten angezeigt. Für eine große Darstellung oben „Große Piano-Roll“ wählen. Pegel und BPM stehen seit 2.6 links unter den Kanalnamen.

Sichtprüfung auf dem Mac mit DemoFiles/Solar_Test.mod: Nach der Analyse sollten auch die leeren Kanäle 3 und 4 ein Taktlineal zeigen. Bei einem Takt und 1/16 müssen pro Viertel drei Zwischenlinien sichtbar sein. Mit 1/4 verschwinden die Zwischenlinien. Die Noten behalten ihre Position.

## 2.5 · Taktlineal und BPM

Nach der Analyse zeigt jeder Kanal ein gemeinsames Zeitraster und links die Klaviatur. C3 entspricht MIDI 60. Der sichtbare Tonumfang passt sich pro Kanal an. Über „Große Piano-Roll“ oben gibt es mehr Platz für die Noten. „Gesamtansicht“ bringt die Instrumente und den Mixer zurück.

- Cyan markiert den Taktanfang, helle Linien die Viertel, dünne Linien die Unterteilung. Der orange Strich folgt der Wiedergabe. Voreinstellung 4/4, vier Takte, 1/16. Wählbar sind 1, 2, 4 oder 8 Takte und 1/4, 1/8, 1/16 oder 1/32. Für 1/32 auf kleinen Bildschirmen am besten 1 oder 2 Takte wählen.
- Klick ins Taktlineal springt zur Position. Der Regler über den Spuren verschiebt alle Kanäle gemeinsam in Taktschritten. „Hier ist 1“ setzt den Taktanfang an die aktuelle Position, „Ab Start“ setzt ihn zurück. Vorlauf erscheint als Takt 0 oder mit negativen Zahlen. Das Raster ist rein visuell. Es gibt keinen Metronomton, keine Quantisierung und keine Änderung der exportierten Startpunkte.
- Das Feld TEMPO folgt der Wiedergabe. „Verlauf“ springt zu einem Eintrag. Tracker liefern Tempo und Speed. Für klassische MODs und libxmp gelten vier Zeilen pro Viertel. Die BPM können vom Rohwert abweichen. Die Anzeige „Analyse“ enthält die Erstellung der Audiovorschau.
- SID verwendet eine Schätzung aus Gate- und Frequenzänderungen in Abschnitten von ungefähr 16 Sekunden. Der Suchbereich reicht von ungefähr 72 bis 200 BPM. Eine klare Pulsfolge kann auch das halbe oder doppelte musikalische Tempo sein. „Kein Puls“ bedeutet, dass es keinen ausreichenden Messwert gibt. In solchen Abschnitten greift die oben beschriebene Tempoautomatik.

Die Linux-Tests prüfen die Engine mit und ohne libxmp, SID-Pulsfolgen, Tracker-Änderungen und MIDI-Nachkommastellen. Der Mac-Test in Tests/Test.command umfasst die Swift-Typprüfung und den Wechsel zwischen Sekunden und Viertelpositionen. Die macOS-Oberfläche und der Mac-Test wurden hier nicht ausgeführt.

Version 2.4.1 ergänzt das fehlende Swift-Feld xmp und verwendet explizite Datentypen in der Instrumentenliste. Tests/Test.command prüft auf dem Mac zusätzlich die Swift-Typen.

## 2.4 · WAV-Spuren für Logic und Instrumente

1. Datei öffnen, Subsong auswählen und die Dauer prüfen. Bei SID das gewünschte Chipmodell wählen.
2. Unten unter „WAV-Export“ den Eintrag „Alle Stimmen · je eine WAV“ wählen. Einen Zielordner bestimmen. Das Programm legt darin einen neuen Unterordner an und öffnet ihn nach Abschluss. Bei gleichem Namen wird hochgezählt.
3. Alle Spurdateien gemeinsam in Logic auf getrennte Audiospuren ziehen. Alle am selben Takt beginnen lassen. Stille am Anfang gehört zum Timing. Der Gesamtmix dient zum Vergleich und sollte dabei stumm bleiben.

„Alle Stimmen“ umfasst auch leere Kanäle und Geräuschstimmen ohne MIDI-Noten. „Angehakte MIDI-Spuren als WAV“ folgt den Häkchen. „WAV“ neben dem Spurnamen rendert nur diese Spur. Die Dateien verwenden die Originaltonhöhe und den internen Mixpegel, unabhängig von Transposition, Abhörlautstärke, Solo und Mute. PCM mit 16 Bit, Tracker 48 kHz stereo, SID ungefähr 44,1 kHz mit laufzeitangepasster Rate, bei einem Chip mono. Die SID-Stimmen entstehen als Solo-Durchläufe. Wegen gemeinsamer Filter, Samples und anderer Wechselwirkungen kann die Addition vom Gesamtmix abweichen. Quelle und Bibliotheken bis zum Ende unverändert lassen.

### Instrumente

Im Bereich der aktiven Spur „Instrumente“ oder „SID-Klangvarianten“ aufklappen. Ein Klick auf eine Zeit springt zur ersten gefundenen Verwendung.

- Tracker mit libopenmpt: Die Nummern und Namen stammen aus expliziten Pattern-Einträgen. „WAV“ beim Instrument rendert seine Einsätze über alle Kanäle und die gesamte Songdauer. Der Sammelpunkt im WAV-Menü rendert jedes verwendete Instrument separat. Ein Instrument kann mehrere Samples benutzen.
- „PCM-Samplebank extrahieren“ speichert einzelne Samples als WAV samt Samples.txt mit Loop-Positionen in Frames. Klassische 31-Sample-Vierkanal-MODs mit M.K., M!K!, 4CHN oder FLT4 werden direkt gelesen (PAL-Referenz und Finetune). Weitere Formate erfordern libxmp. Dort gilt 8363 Hz als Abspielreferenz. Originalstimmung und Mapping ggf. im Sampler anpassen. Loops stehen in der Textdatei. Syntheseinstrumente ohne PCM werden übersprungen.
- C64: „SID-Klänge“ speichert pro Stimme bis zu 128 verschiedene Kombinationen aus Wellenform, ADSR, Kontrollbyte und Pulsbreite beim Notenstart. Instrumente.txt ordnet sie kurzen WAV-Ausschnitten zu. Die Ausschnitte reichen höchstens bis zum erkannten Notenende oder zwei Sekunden. Für Rauschen die Option aktivieren und neu analysieren. Dynamische Klänge können mehrere Einträge erzeugen. Das Verfahren rekonstruiert keine editierbaren Original-Presets, vollständigen Hüllkurven oder Playerprogramme.

### Amiga-Kompatibilität

libopenmpt bleibt der erste Player. Wenn er ein Modul ablehnt, probiert die App automatisch libxmp, sofern beim Kompilieren vorhanden. Für diesen Zusatzplayer und weitere Samplebanken vor dem Build libxmp mit xmp.h und libxmp.dylib installieren. Bei Homebrew z. B. „brew install libxmp“. Auch /opt/local wird durchsucht. Anschließend in Xcode erneut bauen. Ohne libxmp bleiben Basisfunktionen, MOD-Sampleextraktion und Kanalexport verfügbar. „Analysehinweise“ listet die eingebauten Formate bei Tracker-Dateien. Die Auswahl hängt von den installierten Versionen ab. Spezielle Amiga-Replayer und eingebettete 68000-Routinen sind nicht allgemein abgedeckt.

Für klassische MOD/XM-Effekte berücksichtigt die MIDI-Auswertung zusätzlich Arpeggio 0xy, 1xx/2xx, 5xy/6xy und Axy näherungsweise. Der Zusatzplayer liefert WAV und grundlegende Pattern-Noten. Instrument-Solo steht dort nicht zur Verfügung.

Die Linux-Tests liefen mit und ohne libxmp 4.6.2. Geprüft wurden SID-, MOD- und XM-Spuren, Instrumenttrennung mit zwei MOD-Slots und PCM-Extraktion. Die Swift-Syntax wurde geprüft. Die Oberfläche, die SID-Kurzausschnitte über AVAudioFile und der Import in Logic benötigen noch einen Praxistest unter macOS.

## Neu in Version 2.3

Öffne eine SID und wähle im LED-Feld Auto, 6581 oder 8580. Auto verwendet die Vorgaben der Datei und bei unbekanntem Modell den 6581. Das Feld „SID 1“ zeigt das Modell des ersten Chips. Die manuelle Wahl gilt für alle Chips der Datei. Beim Öffnen einer neuen Datei ist Auto aktiv. Der Wechsel rendert die Vorschau neu und setzt die Wiedergabe an derselben Stelle fort. Solo, Mute und MIDI-Auswahl bleiben erhalten. Die Klangunterschiede hängen unter anderem vom Filtereinsatz ab. MIDI enthält keine SID-Klangemulation.

### LED-Pegelanzeige

- Die drei Stimmen jedes SID werden separat im Hintergrund als Solo-Durchläufe gemessen. Während „Messe Stimmen …“ können einzelne Anzeigen noch fehlen. Geteilte Filter, Samples und die SID-Mischung können dazu führen, dass die Summe von den Einzelwerten abweicht.
- MASTER L und R basieren auf den PCM-Spitzen des aktuellen Vorschaumixes. Bei einem einzelnen SID ist der Ausgang mono und beide Balken zeigen denselben Wert. Multi-SID und Tracker werden stereo gemessen.
- Pro Balken stehen 60 Segmente für −60 bis 0 dBFS. Gelb beginnt bei −12 und Rot bei −3 dBFS. Die Anzeige nutzt etwa 30 Messblöcke pro Sekunde, ca. 100 ms Anzeigefenster und 1 s Spitzenwertspeicher. Der Zahlenwert berücksichtigt den Lautstärkeregler der App. Die Messung erfolgt vor dem macOS-Ausgang und der Apollo. Es handelt sich um Sample Peaks, keine True-Peak-, RMS-, LUFS- oder SPL-Messung.
- Zum Test DemoFiles/Solar_Test.sid abspielen, eine Stimme mit S isolieren und M ausprobieren. Für unabhängige L/R-Pegel Solar_Test.mod öffnen.

Die Engine-Tests prüfen die Pegel gegen PCM-Daten, Solo-Stimmen beider Modelle, Chipvorgaben, unterschiedliche Filterausgabe sowie zwei SID-Chips mit getrennten Stereokanälen. Die macOS-Oberfläche wurde nur syntaktisch überprüft.

Native macOS-Sequoia-App mit deutschem SwiftUI-Frontend und C++17-Konverter.
Für die Rekonstruktion historischer Amiga-Tracker-Musik und C64-SID-Musik in Logic Pro.

## Installation – einmalig

1. ZIP in einen eigenen Ordner entpacken. Version 2.3 bleibt separat erhalten.
2. Xcode mit macOS-15-SDK oder neuer einmal starten. Benötigt werden libopenmpt ab 0.7 mit libopenmpt_ext.h und libsidplayfp 3.x mit SIDLiteBuilder. Getestete Engine-Kombination ist 0.7.13 und 3.2.0.
3. Bestehende MacPorts-Installation unter /opt/local zuerst verwenden. Das Skript sucht zusätzlich in /usr/local und /opt/homebrew. Bei bereits vorhandenen passenden Bibliotheken entfällt die Installation. Alternativ mit Homebrew im Terminal `brew install libopenmpt libsidplayfp` ausführen. Für einen abweichenden Installationsort kann RETRO_PREFIX gesetzt werden.
4. Xcode-Projekt **SolarQuestRetroMIDI.xcodeproj** per Doppelklick öffnen; das gemeinsame Scheme SolarQuestRetroMIDI und "My Mac" auswählen, Product → Run (⌘R).
   Der Xcode-Build baut die C++-Engine über BuildEngine.sh und legt sie in die App.
   Alternativ Build.command per Doppelklick (oder im Terminal im entpackten Ordner `/bin/bash Build.command`).
5. Die fertige App liegt bei Build.command unter `Build/Build/Products/Release/Solar@uest Retro MIDI Converter.app`. Den Finder öffnet das Skript nach erfolgreicher Signaturprüfung.
6. Erst mit den mitgelieferten selbst erzeugten Testdateien testen, danach mit eigenen rechtmäßig verfügbaren Musikdateien.

Die App wird für die native Architektur deines Macs gebaut. Für einen späteren Apple-Silicon-Mac Bibliotheken dort installieren und erneut bauen. Es ist **kein Universal-Binary**, da die beiden dynamischen Bibliotheken architekturspezifisch installiert sind. Nach dem Build die Bibliotheken installiert lassen. Kein Developer-Konto und keine Gatekeeper-/SIP-Deaktivierung notwendig; die lokal erzeugte App ist nicht notarisiert. Die App hat keine Netzwerkfunktion, die Installation der Bibliotheken benötigt jedoch Internetzugang.

## Subsongs und Länge in 2.2

Beim Öffnen liest die App die Anzahl der Subsongs und wählt den voreingestellten SID-Titel oder den ersten Tracker-Titel. Ein Wechsel im Menü startet die Analyse automatisch und setzt die Wiedergabe an den Anfang. Die Wiedergabe beginnt mit Play. Die Zahl der Stimmen ist unabhängig von der Anzahl der Titel. Beim Export mehrerer verfügbarer Titel enthält der vorgeschlagene Dateiname die Nummer des aktuellen Subsongs.

„Dauer automatisch“ ist für jede neu geöffnete Datei eingeschaltet.

- Tracker verwenden die von libopenmpt gemeldete Dauer des gewählten Titels oder das Wiedergabeende, höchstens 30 Minuten.
- Bei SID prüft die App zuerst die lokale HVSC-Datei Songlengths.md5 anhand der Dateiprüfsumme und Subsongnummer. Die Datei ist optional und wird nicht mitgeliefert. „Songlengths.md5 wählen“ merkt sich den Pfad. Ohne gespeicherten Pfad sucht die App im Musikordner und bis zu sieben Ebenen darüber, jeweils auch in DOCUMENTS. Datenbankzeiten sind auf 30 Minuten begrenzt.
- Fehlt ein Treffer, prüft die Engine die SID-Register. Zehn Sekunden ohne aktive Gates nach Beginn gelten als Pause, zwei Sekunden Nachklang bleiben. Eine ausreichend abwechslungsreiche, 30 Sekunden lang nahezu gleiche Wiederholung mit mindestens 60 Sekunden Abstand gilt als möglicher Neustart. Diese Schätzungen können lange Pausen, Refrains oder Samples falsch deuten. Orange kennzeichnet Schätzungen und Zeitlimits. Ohne erkennbares Ende stoppt die Suche nach zehn Minuten.
- Bei Bedarf Automatik ausschalten, 1 bis 1800 Sekunden eintragen und „Analysieren“ klicken. Für Solo, Mute und MIDI wird die ermittelte SID-Dauer übernommen.

## Probehören in 2.2

- Zum Einstieg DemoFiles/Solar_Test.sid öffnen, „Dauer automatisch“ ausschalten, 10 Sekunden einstellen und „Analysieren“ drücken. Die Demo hält drei Stimmen. Für eine Prüfung des automatischen Seitenwechsels mindestens 20 Sekunden einstellen.
- Nach der Analyse startet „Play“ die emulierte SID- bzw. Tracker-Vorschau. Pause hält die Position. Stopp springt zum Anfang. Der obere Regler springt im Stück, der Lautsprecherregler ändert die Abhörlautstärke.
- Der orange Abspielkopf folgt der Audioposition. Das Zeitfenster wechselt nach der gewählten Taktzahl. Der Regler über den Spuren verschiebt im Stand den sichtbaren Ausschnitt.
- S schaltet eine oder mehrere Stimmen solo, M schaltet stumm. Nach einer Änderung berechnet die Engine den Mix neu und setzt eine laufende Wiedergabe fort. Bei langen Stücken kann das dauern. „Mix zurücksetzen“ aktiviert alle Kanäle.
- Die Häkchen links steuern nur den Export. Zum Test alle drei anhaken und eine Stimme solo hören. Die MIDI-Datei sollte drei Instrumentenspuren und eine Tempospur enthalten. Die Transposition wirkt nur auf MIDI.
- Die Audio-Vorschau entsteht lokal als temporäre PCM-Datei (Tracker und Multi-SID Stereo, einzelner SID Mono). Sie wird nach dem Einlesen gelöscht. Die Quelle während einer Sitzung unverändert lassen. Für den Export und neue Mischungen wird sie erneut gelesen.
- Die Piano-Roll zeigt die MIDI-Grundnoten. Pitch-Bend- und Expression-Kurven sind im MIDI-Export enthalten. In Logic den Pitch-Bend-Bereich des Instruments bei Bedarf an den exportierten RPN-Wert anpassen.

## Bedienung

- Musikdatei per Drag-and-drop oder „Datei öffnen“ laden. Die Analyse startet automatisch.
- Tracker: MOD, XM, S3M, IT, MED und weitere von libopenmpt erkannte Tracker-Formate.
  Die konkrete Kompatibilität hängt von der installierten Bibliothek und dem jeweiligen Modul ab.
- C64: PSID/RSID-Dateien (normalerweise .sid). SID-Magic wird geprüft.
  Die Emulation wird mit libsidplayfp ausgeführt, nicht durch Audio-Pitch-Tracking.
- Dauer (manuell 1–1800 Sekunden), BPM (0 = Auto für SID und Tracker), Subsong (Menü)
  und Rausch-Stimmen nach Wunsch einstellen und „Analysieren“ klicken.
- Kanal anklicken für Piano-Roll; bei langen Stücken Zeitbereich verschieben.
- Checkboxen der benötigten Spuren anklicken und „MIDI exportieren“ wählen.
  Typ 1: ein Tempo-Track plus je eine getrennte MIDI-Spur pro ausgewähltem Kanal.
  Nur eine Spur ausgewählt = Einzelspur-MIDI.
- „Transpose“ verschiebt die MIDI-Noten beim Export um bis zu ±48 Halbtöne.
  Noten außerhalb des MIDI-Bereichs werden ausgelassen.
- MIDI-Datei im Finder ablegen und in Logic auf eine leere Projektfläche oder Instrumentenspur ziehen.
  Instrumente selbst auswählen, z. B. Icarus, Dune 3 oder TD-3 über externes MIDI.
- Bei SID-Stücken am besten zuerst einen kurzen Ausschnitt analysieren und dann
  Tempo, Subsong und Dauer am gehörten Original prüfen.
  Bei SID auf den Hinweis zur Sicherheit der Pulsschätzung achten.

## Optionale ROMs für RSID

Manche RSID-Stücke benötigen KERNAL, BASIC oder Character-ROM; es werden keine
proprietären ROMs mitgeliefert. Falls du rechtmäßig erworbene ROM-Abbilder hast, lege
sie in einen Ordner mit den exakten Namen `kernal.rom` (8192 Bytes),
`basic.rom` (8192 Bytes) und optional `chargen.rom` (4096 Bytes). Wähle diesen über
„ROM-Ordner (optional)“ und analysiere erneut. Nicht alle RSID-Titel sind kompatibel.
Keine PRG-, D64-, MUS- oder anderen C64-Dateien werden ausdrücklich unterstützt.

## Konvertierungsdetails – keine verlustfreie Kopie

### Tracker
libopenmpt spielt intern das Modul ab. Die Engine liest die tatsächliche Abfolge der
Pattern-Zeilen ca. alle 1 ms und erfasst Noten, Notenende bzw. neue Note und bestimmte
Lautstärkeinformationen. Pattern-Breaks und Sprünge werden über den Player verfolgt.
Im Automatikmodus wird eine MIDI-Tempospur mit den erkannten Wechseln ausgegeben. Notenlängen sind Näherungen: Samples können
früher enden, und Tracker-Effekte (Pitch Slides, Retrigger, Delay, Arpeggios,
Hüllkurven, Sample-Tuning usw.) werden nicht vollständig rekonstruiert.
Für MOD/XM werden Cxx, EDx und ECx sowie klassische Effekte 3xx (Portamento), 4xx (Vibrato) und 7xx (Tremolo) näherungsweise ausgewertet. Das Modell nutzt klassische Perioden und Sinusmodulation. Andere Wellenformen, lineare XM-Frequenzen und kombinierte Effekte können abweichen. Andere Trackerformate verwenden die grundlegende Notenextraktion.

### SID
Die Engine basiert auf libsidplayfp 3.x. Sie tastet Frequenz- und Control-Register
ca. alle 1 ms ab und berechnet die Frequenz mit dem PAL- oder NTSC-Clock. Pro Chip
entstehen drei getrennte Stimmen (bis zu drei Chips/neun Stimmen). Gate, Frequenz und
Wellenform führen zu approximierten MIDI-Noten. Attack und Sustain liefern eine Velocity-Schätzung. Impulse unter 2,5 ms werden entfernt. Das kann sehr kurze gewollte Noten betreffen. Kleine Tonhöhenbewegungen bei gehaltenem Gate werden in Pitch Bend übersetzt, größere Sprünge können als neue Note erscheinen. Die globale SID-Lautstärke steuert CC11. Lautstärke der einzelnen Hüllkurven und digitale Samples werden damit nicht getrennt erfasst.
Der Pitch-Bend-Bereich wird je Spur von ±2 bis ±24 Halbtönen per RPN 0 gesetzt. Reine Rausch-Wellenformen sind standardmäßig ausgeblendet
(Option aktivierbar, resultierende Tonhöhe ist keine zuverlässige Schlagzeugzuordnung).
Arpeggios, hartes Sync/Ringmodulation, PWM, Noise, Sample-Tricks, Filter, ADSR
und Vibrato können über MIDI nicht originalgetreu dargestellt werden. Klangfarbe
und SID-Registerautomation werden nicht exportiert.
Die Analyse ist durch das Zeitlimit und 250.000 Note-ons begrenzt.

Bei mehr als 16 Tracker-Spuren wiederholen sich MIDI-Kanalnummern nach 16; die
MIDI-Tracks bleiben getrennt. Für eindeutige Kanalzuordnung ggf. weniger Spuren
je Export auswählen. Beim Import in Logic die einzelnen Spuren überprüfen.

## Mitgelieferte Original-Testdateien

- DemoFiles/Solar_Test.mod: synthetisches ProTracker-MOD mit zwei aktiven Kanälen,
  zwei leeren Kanälen, drei bzw. zwei Noten.
- DemoFiles/Solar_Test.xm: entsprechendes originales FastTracker-II-Testmodul.
- DemoFiles/Solar_Test.mid: geprüfter MIDI-Export des MOD-Testmoduls.
- DemoFiles/Solar_Test.sid: synthetisches PSID v2 PAL mit drei Stimmen.
  Keine fremden Songs, Samples oder ROMs.

## Eigener Testlauf

Im Projektordner auf dem Mac:
```bash
/bin/bash Tests/Test.command
```
Benötigt Python 3 (z. B. Xcode-/Homebrew-Installation) und die oben genannten
Bibliotheken. Das Skript baut die CLI in einem temporären Verzeichnis,
führt den strukturellen MOD/XM→MIDI-Test und den SID→MIDI-Integrationstest sowie
die SID-Register-Tests aus. Keine echten Musikverzeichnisse werden verändert.

## Teststatus

Unter Linux x86_64 wurden die C++-Engine und die Registertests kompiliert. MOD, XM, PSID, MIDI-Struktur, Spurauswahl, Transposition, Fehlerfälle, Vorschau-Dauer, Solo, Stummschaltung, kurze Gate-Impulse, Tonhöhen- und Lautstärkeänderungen sowie ausgewählte MOD-Effekte wurden mit Testdaten geprüft.
SwiftUI, AVAudioPlayer, Xcode-Build, macOS-Signatur, Apple Silicon und der Import in Logic müssen auf dem Mac geprüft werden. Keine Praxistests mit RSID-ROMs, S3M, IT oder MED.

## Lizenz / Bibliotheken / Dokumentation

Projektquellcode: GPL-2.0-or-later, siehe COPYING und LICENSE.md.
Bibliotheken werden nicht gebündelt:
- libopenmpt: https://lib.openmpt.org/doc/group__libopenmpt__c.html
- libsidplayfp: https://libsidplayfp.github.io/libsidplayfp/html/classsidplayfp.html
- SID-Format: https://www.hvsc.c64.org/faq

## Spuransicht 2.1

„Alle Spuren“ zeigt bis zu drei Piano-Rolls gleichzeitig. Weitere Kanäle sind durch Scrollen erreichbar. Alle Spuren teilen die Zeitachse. Der Tonhöhenbereich wird pro Spur angepasst.
Klicke in eine Piano-Roll, um die zugehörigen Einstellungen zu wählen. Ein Klick auf den Namen links oder „Einzeln“ vergrößert die Spur. Das Farbfeld ändert die Farbe im Konverter für die aktuelle Datei. Die Farben werden nicht an Logic übertragen.
„Spur“ und „Global“ werden beim Export addiert. Die Notenansicht und der Originalton bleiben unverändert. „Reset“ setzt Farbe und Transposition dieser Spur zurück. „Einzel-MIDI“ exportiert die aktive Spur unabhängig von den Häkchen. „MIDI exportieren“ verwendet die angehakten Spuren. Einzelne Noten lassen sich nach dem Import in Logic bearbeiten.
