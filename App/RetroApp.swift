import CryptoKit
import AVFoundation
import Combine
import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct RetroNote: Decodable {
    let start: Double
    let end: Double
    let pitch: Int
    let velocity: Int
    let cents: Double
}
struct RetroSound: Decodable, Identifiable {
    var id: String { label }
    let label: String
    let start: Double
    var slot: Int? { label.split(separator: " ").first.flatMap { Int($0) } }
}
struct RetroTrack: Decodable {
    let sounds: [RetroSound]
    let name: String
    let notes: [RetroNote]
    let low: Int
    let high: Int
    enum CodingKeys: String, CodingKey { case name, notes, sounds }
    init(name: String, notes: [RetroNote], sounds: [RetroSound]) {
        self.sounds = sounds
        self.name = name
        self.notes = notes
        let bottom = max(0,(notes.map(\.pitch).min() ?? 48)-2)
        low = bottom
        high = min(127,max(bottom+12,(notes.map(\.pitch).max() ?? 72)+2))
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(name: c.decode(String.self, forKey: .name), notes: c.decode([RetroNote].self, forKey: .notes), sounds: c.decode([RetroSound].self, forKey: .sounds))
    }
    func visible(_ start: Double, _ end: Double) -> ArraySlice<RetroNote> {
        var left = 0
        var right = notes.count
        while left < right {
            let middle = (left+right)/2
            if notes[middle].end <= start { left = middle+1 } else { right = middle }
        }
        var stop = left
        while stop < notes.count && notes[stop].start < end { stop += 1 }
        return notes[left..<stop]
    }
}
// Quarter-note coordinates shared by all lanes. Integrate tempo changes
// once, then use a binary search for drawing and seeking.
struct BeatGrid {
    struct Segment {
        let start: Double
        let beat: Double
        let rate: Double
    }
    private var parts: [Segment] = []
    init(_ song: RetroSong, fixed: Bool) {
        let fixedMicros = (60_000_000.0/max(1,song.bpm)).rounded()
        parts = [Segment(start: 0, beat: 0, rate: 1_000_000.0/fixedMicros)]
        if !fixed {
            for p in song.autoMap {
                guard let last = parts.last, p.time >= last.start, p.micros > 0 else { continue }
                let beat = last.beat + (p.time-last.start)*last.rate
                if p.time == last.start { parts.removeLast() }
                parts.append(Segment(start:p.time,beat:beat,rate:1_000_000.0/p.micros))
            }
        }
    }
    private func find(_ x: Double, _ key: KeyPath<Segment,Double>) -> Segment {
        var a = 0, b = parts.count
        while a < b {
            let mid = (a+b)/2
            if parts[mid][keyPath:key] <= x { a = mid+1 } else { b = mid }
        }
        return parts[max(0,a-1)]
    }
    func beat(_ t: Double) -> Double {
        let p = find(t, \.start)
        return p.beat + (t-p.start)*p.rate
    }
    func seconds(_ beat: Double) -> Double {
        let p = find(beat, \.beat)
        return p.start + (beat-p.beat)/p.rate
    }
}

private struct PianoGrid: View {
    let track: RetroTrack
    let color: Color
    let map: BeatGrid
    let origin: Double
    let startBar: Int
    let bars: Int
    let divisions: Int
    let position: Double
    let compact: Bool
    let seek: (Double) -> Void
    private let keys: CGFloat = 40
    private let ruler: CGFloat = 25
    private var first: Double { origin + Double(startBar*4) }
    private var span: Double { Double(bars*4) }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment:.topLeading) {
                Canvas { ctx,size in
                    paint(&ctx,size)
                }
                rulerLayer(geo.size)
                Canvas { ctx,size in
                    paintNotes(&ctx,size)
                }
            }.frame(width:geo.size.width,height:geo.size.height)
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { pt in
                guard pt.y <= ruler, pt.x >= keys else { return }
                let fraction = Double((pt.x-keys)/max(1,geo.size.width-keys))
                seek(map.seconds(first + fraction*span))
            }
        }
        .frame(maxWidth:.infinity)
        .frame(height:compact ? 152 : 365)
        .background(Color(red:0.065,green:0.085,blue:0.115))
        .clipShape(RoundedRectangle(cornerRadius:5))
    }

    private func paint(_ ctx: inout GraphicsContext,_ size: CGSize) {
        let width = max(1,size.width-keys)
        let h = size.height-ruler
        let step = h/CGFloat(track.high-track.low+1)
        let dark = Color(red:0.07,green:0.09,blue:0.12)
        let light = Color(red:0.80,green:0.85,blue:0.92)
        for p in track.low...track.high {
            let y = ruler+CGFloat(track.high-p)*step
            let black = [1,3,6,8,10].contains(p%12)
            let row = CGRect(x:0,y:y,width:size.width,height:step)
            ctx.fill(Path(row),with:.color(black ? .black.opacity(0.35) : .white.opacity(0.055)))
            let key = CGRect(x:0,y:y,width:keys-1,height:max(0.6,step-0.5))
            ctx.fill(Path(key),with:.color(light))
            if black {
                ctx.fill(Path(CGRect(x:0,y:y,width:keys*0.68,height:step)),with:.color(dark))
            }
            let boundary = CGRect(x:keys,y:y+step-0.6,width:width,height:0.9)
            ctx.fill(Path(boundary),with:.color(.white.opacity(p%12 == 0 ? 0.55 : 0.16)))
            if p%12 == 0 && step*12 > 12 {
                let name = Text("C\(p/12-2)").font(.system(size:10,weight:.bold,design:.monospaced)).foregroundColor(.white)
                let center = min(size.height-6,max(ruler+6,y+step/2))
                ctx.fill(Path(CGRect(x:1,y:center-5.5,width:25,height:11)),with:.color(dark))
                ctx.draw(name,at:CGPoint(x:13,y:center))
            }
        }
    }

    // Keep the ruler and timing lines independent of note rendering.
    private func rulerLayer(_ size: CGSize) -> some View {
        let w = max(1,size.width-keys)
        let dx = w / CGFloat(bars*4)
        let split = max(1,divisions/4)
        return ZStack(alignment:.topLeading) {
            Rectangle().fill(Color(red:0.06,green:0.14,blue:0.22))
                .frame(width:size.width,height:ruler)
            Text("4/4").font(.caption.bold()).foregroundStyle(.white)
                .frame(width:keys,height:ruler)
            ForEach(0..<(bars*4*split),id: \.self) { i in
                let major = i % (split*4) == 0
                let quarter = i % split == 0
                let x = keys + CGFloat(i)*dx/CGFloat(split)
                let y: CGFloat = major ? 0 : (quarter ? ruler-7 : ruler)
                Rectangle()
                    .fill(major ? Color.cyan : Color.white.opacity(quarter ? 0.62 : 0.29))
                    .frame(width:major ? 2 : 1, height:max(1,size.height-y))
                    .offset(x:x.rounded(),y:y)
            }
            ForEach(0..<(bars*4),id: \.self) { i in
                let isBar = i%4 == 0
                if isBar || dx >= 40 {
                    Text(isBar ? String(startBar+i/4+1) : String(i%4+1))
                        .font(.system(size:isBar ? 13 : 10, weight:.bold, design:.monospaced))
                        .foregroundStyle(isBar ? Color.white : Color.cyan)
                        .frame(width:max(1,dx*(isBar ? 2 : 1)-4),height:ruler,alignment:.leading)
                        .offset(x:keys+CGFloat(i)*dx+5)
                }
            }
        }.frame(width:size.width,height:size.height,alignment:.topLeading)
    }

    private func paintNotes(_ ctx: inout GraphicsContext,_ size: CGSize) {
        let width = max(1,size.width-keys)
        let h = size.height-ruler
        let step = h/CGFloat(track.high-track.low+1)
        let beatWidth = width/CGFloat(span)
        func x(_ sec: Double) -> CGFloat {
            keys + CGFloat(map.beat(sec)-first)*beatWidth
        }
        for n in track.visible(map.seconds(first),map.seconds(first+span)) {
            let left = max(keys,x(n.start))
            let right = min(size.width,x(n.end))
            let y = ruler+CGFloat(track.high-n.pitch)*step
            let rect = CGRect(x:left,y:y+0.4,width:max(1.5,right-left-0.6),height:max(1.6,step-0.8))
            ctx.fill(Path(roundedRect:rect,cornerRadius:1.5),with:.color(color.opacity(0.65+Double(n.velocity)/365)))
        }
        let head = x(position)
        if head>=keys && head<=size.width {
            ctx.fill(Path(CGRect(x:head,y:0,width:2,height:size.height)),with:.color(.orange))
        }
    }
}

struct TempoPoint: Decodable {
    let start: Double
    let bpm: Double
    let clock: Double
    let speed: Int
    let quality: Int
    var detail: String {
        switch quality {
        case 3: return String(format:"Tracker %.2f · Speed %d",clock,speed)
        case 2: return "SID · Schätzung · gleichmäßiger Puls"
        case 1: return "SID · Schätzung · unsicher"
        default: return "SID · Rhythmus nicht eindeutig"
        }
    }
    var title: String {
        let seconds = Int(start)
        let time = String(format:"%02d:%02d.%03d",seconds/60,seconds%60,Int(start*1000)%1000)
        return time + (bpm > 0 ? String(format:" · %.2f BPM",bpm) : " · unklar")
    }
}
struct MidiPoint: Decodable {
    let time: Double
    let micros: Double
    var bpm: Double { 60_000_000.0 / micros }
}
struct RetroSong: Decodable {
    let tempoFallback: Bool
    let autoMap: [MidiPoint]
    func midiRate(at time: Double) -> Double {
        var a = 0, b = autoMap.count
        while a < b {
            let mid = (a+b)/2
            if autoMap[mid].time <= time { a = mid+1 } else { b = mid }
        }
        return a > 0 ? autoMap[a-1].bpm : bpm
    }

    let tempos: [TempoPoint]
    func tempo(at time: Double) -> TempoPoint? {
        var a = 0
        var b = tempos.count
        while a < b {
            let m = (a+b)/2
            if tempos[m].start <= time { a = m+1 } else { b = m }
        }
        return a > 0 ? tempos[a-1] : nil
    }

    let xmp: Bool
    let name: String
    let format: String
    let model: Int
    let peaks: [[Int]]
    let duration: Double
    let source: String
    var durationLabel: String {
        switch source {
        case "Database": return "SID-Datenbank"
        case "Tracker": return "Modulende"
        case "Loop": return "Geschätzt · Wiederholung"
        case "Silence": return "Geschätzt · Pause"
        case "Limit": return "Zeitlimit erreicht · Ende offen"
        default: return "Manuell"
        }
    }
    var bpm: Double
    let subsongs: Int
    let selectedSong: Int
    let warnings: [String]
    let tracks: [RetroTrack]
}
struct ConversionOptions: Equatable {
    var model = 0
    var savedEnd = 0.0
    var automatic = true
    var database = ""
    var seconds = 240
    var bpm = 0.0
    var song = 0
    var noise = false
    var romFolder: URL?
    var arguments: [String] {
        var args = ["--seconds", automatic ? String(savedEnd) : String(seconds), "--bpm", String(bpm), "--song", String(song)]
        args += ["--model", String(model)]
        if automatic && !database.isEmpty { args += ["--database",database] }
        if noise { args.append("--noise") }
        if let romFolder { args += ["--rom-dir",romFolder.path] }
        return args
    }
}
enum RetroError: LocalizedError {
    case message(String)
    var errorDescription: String? { if case let .message(m) = self { return m }; return nil }
}
struct Engine {
    static func run(input: URL, options: ConversionOptions, other: [String] = []) throws -> RetroSong {
        guard let executable = Bundle.main.url(forResource: "retro-engine", withExtension: nil) else {
            throw RetroError.message("Konverter-Engine fehlt. Build-Anleitung im Projekt beachten.")
        }
        let task = Process()
        task.executableURL = executable
        task.arguments = [input.path] + options.arguments + other
        let stdout = Pipe()
        // Errors and JSON share a pipe; no second pipe to block the child process.
        task.standardOutput = stdout
        task.standardError = stdout
        try task.run()
        let bytes = stdout.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        guard task.terminationStatus == 0 else {
            throw RetroError.message(String(data: bytes, encoding: .utf8) ?? "Konverter konnte nicht ausgeführt werden.")
        }
        do { return try JSONDecoder().decode(RetroSong.self, from: bytes) }
        catch { throw RetroError.message("Ausgabe der Engine konnte nicht gelesen werden: " + error.localizedDescription) }
    }
}

enum BankMode: Equatable {
    case all, checked, mix, instruments, samples, patches, one(Int), instrument(Int)
}
enum Bank {
    static func write(_ mode: BankMode, _ song: RetroSong, _ settings: ConversionOptions,
                      _ input: URL, _ parent: URL, _ checked: [Int], progress: (String) -> Void) throws -> URL {
        let fm = FileManager.default
        let stem = String(input.deletingPathExtension().lastPathComponent.prefix(40))
        let base = stem + "-Subsong-\(song.selectedSong)-WAV"
        let staging = parent.appendingPathComponent(".Retro-" + UUID().uuidString)
        try fm.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: staging) }
        var report = "\(song.name) · \(song.format) · Subsong \(song.selectedSong) · \(song.duration) s\n"
        if song.model > 0 { report += "SID 1 · \(song.model) · Klangwerte am Notenstart\n" }
        var jobs: [(String,[String],Int?)] = []
        let ids = song.tracks.indices
        let slots = Set(song.tracks.flatMap { $0.sounds.compactMap { $0.slot } }).sorted()
        switch mode {
        case .mix: jobs.append(("Mix",[],nil))
        case .samples:
            _ = try Engine.run(input: input, options: settings, other: ["--samples", staging.path])
        case .instruments, .instrument(_):
            var chosen = slots
            if case let .instrument(id) = mode { chosen = [id] }
            for id in chosen { jobs.append(("Instrument-\(id)",["--instrument",String(id)],nil)) }
        default:
            var chosen = mode == .checked ? checked : Array(ids)
            if case let .one(i) = mode { chosen = [i] }
            for i in chosen {
                let args = ids.filter { $0 != i }.flatMap { ["--mute",String($0)] }
                let name = String(format: "%02d-",i+1) + song.tracks[i].name
                jobs.append((name,args,i))
            }
        }
        if jobs.isEmpty && mode != .samples { throw RetroError.message("Keine Instrumente oder Spuren ausgewählt.") }
        for (i,t) in song.tracks.enumerated() {
            report += "\n\(i+1) · \(t.name)\n"
            for sound in t.sounds.sorted(by: { $0.start < $1.start }) {
                report += String(format:"%.4f s  ",sound.start) + sound.label + "\n"
            }
        }
        let exact = song.model > 0 ? ["--seconds",String(song.duration)] : []
        var clips = 0
        for (n,job) in jobs.enumerated() {
            progress("WAV \(n+1)/\(jobs.count) · " + job.0)
            let url = staging.appendingPathComponent(job.0 + ".wav")
            let args = exact + job.1 + ["--wave",url.path]
            let rendered = try Engine.run(input: input, options: settings, other: args)
            guard abs(rendered.duration-song.duration)<0.002, rendered.tracks.count == song.tracks.count else {
                throw RetroError.message("Quelldatei geändert. Bitte neu analysieren.")
            }
            if mode == .patches, let i = job.2 {
                let track = song.tracks[i]
                let file = try AVAudioFile(forReading: url)
                let format = file.processingFormat
                let rate = format.sampleRate
                for item in track.sounds.sorted(by: { $0.start < $1.start }) {
                    guard let note = track.notes.first(where: { abs($0.start-item.start)<0.00001 }) else { continue }
                    let start = AVAudioFramePosition(note.start*rate)
                    let end = min(file.length,AVAudioFramePosition(min(note.start+2,note.end)*rate))
                    guard end > start else { continue }
                    let count = AVAudioFrameCount(end-start)
                    guard let buffer = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:count) else {
                        throw RetroError.message("Audiopuffer konnte nicht angelegt werden.")
                    }
                    file.framePosition = start
                    try file.read(into:buffer,frameCount:count)
                    clips += 1
                    let name = "Klang-\(clips)-Stimme-\(i+1)-Note-\(note.pitch).wav"
                    let output = try AVAudioFile(forWriting: staging.appendingPathComponent(name), settings:file.fileFormat.settings)
                    try output.write(from: buffer)
                    report += name + " · " + item.label + "\n"
                }
                try fm.removeItem(at:url)
            }
        }
        if mode == .patches && clips == 0 { throw RetroError.message("Keine SID-Klänge erkannt. Bei Schlagzeug SID-Rauschen aktivieren und neu analysieren.") }
        try report.write(to: staging.appendingPathComponent("Instrumente.txt"),atomically:true,encoding:.utf8)
        var dest = parent.appendingPathComponent(base)
        var version = 1
        while fm.fileExists(atPath: dest.path) {
            version += 1
            dest = parent.appendingPathComponent(base + "-\(version)")
        }
        try fm.moveItem(at: staging,to: dest)
        return dest
    }
}

private func uiText(_ de: String, _ en: String) -> String {
    let language = Bundle.preferredLocalizations(from: ["en", "de"]).first
    return language == "de" ? de : en
}

@main
struct SolarQuestRetroApp: App {
    var body: some Scene {
        WindowGroup("Solar@uest Retro MIDI Converter") {
            MainView().preferredColorScheme(.dark)
                .tint(Color(red: 0.30, green: 0.62, blue: 1.0))
                .frame(minWidth: 850, minHeight: 680)
        }.defaultSize(width: 1080, height: 800)
    }
}

private struct PeakStrip: View {
    let label: String
    let tint: Color
    let samples: [Int]
    let fraction: Double
    let gain: Double
    let active: Bool

    private func db(_ peak: Int) -> Double {
        20 * log10(max(0.000001, Double(peak) * gain / 32768.0))
    }
    var body: some View {
        let end = min(samples.count, max(1, Int(fraction * Double(samples.count)) + 1))
        let recent = samples[max(0,end-3)..<end]
        let level = active ? db(recent.max() ?? 0) : -120.0
        let hold = active ? db(samples[max(0,end-30)..<end].max() ?? 0) : -120.0
        return HStack(spacing: 8) {
            Text(label).foregroundStyle(tint).frame(width: 64, alignment: .leading)
            Canvas { ctx, size in
                let step = size.width / 60
                for i in 0..<60 {
                    let threshold = Double(i-60)
                    let lit = level >= threshold || (hold >= threshold && hold < threshold+1)
                    let led = i >= 57 ? Color(red:1,green:0.19,blue:0.14) :
                        (i >= 48 ? Color(red:1,green:0.75,blue:0.08) : Color(red:0.2,green:1,blue:0.52))
                    let frame = CGRect(x:CGFloat(i)*step,y:1,width:max(1,step-0.8),height:size.height-2)
                    ctx.fill(Path(roundedRect:frame,cornerRadius:1),with:.color(led.opacity(lit ? 1 : 0.095)))
                }
            }.frame(height: 13)
            Text(level < -60 ? "−∞" : String(format:"%.1f",level))
                .foregroundStyle(level >= -3 ? Color.red : Color.white)
                .frame(width: 49,alignment:.trailing)
        }.font(.system(size: 11,weight:.bold,design:.monospaced))
    }
}

private struct MainView: View {
    @State private var master: [[Int]] = []
    @State private var individual: [Int:[Int]] = [:]
    @State private var meterID = UUID()
    @State private var meterFailed = false
    @State private var activeModel = 0
    @State private var player: AVAudioPlayer?
    @State private var cachedGrid: BeatGrid?
    private var grid: BeatGrid? {
        if let cachedGrid { return cachedGrid }
        guard let song = result else { return nil }
        return BeatGrid(song, fixed: options.bpm > 0)
    }
    @State private var anchor = 0.0
    @State private var rollOnly = false
    @State private var bars = 4
    @State private var divisions = 16
    @State private var contentID = ""
    @State private var analysisSeconds = 0.0
    @State private var position = 0.0
    @State private var volume = 0.7
    @State private var playing = false
    @State private var solos = Set<Int>()
    @State private var mutes = Set<Int>()
    private let pulse = Timer.publish(every: 1.0/30, on: .main, in: .common).autoconnect()
    @AppStorage("SIDDatabasePath") private var savedDatabase = ""
    @State private var catalog: RetroSong?
    @State private var input: URL?
    @State private var result: RetroSong?
    @State private var resultOptions: ConversionOptions?
    @State private var options = ConversionOptions()
    @State private var enabled = Set<Int>()
    @State private var focus = 0
    @State private var overview = true
    @State private var colors: [Int: Color] = [:]
    @State private var shifts: [Int: Int] = [:]
    private func ink(_ index: Int) -> Color {
        let defaults: [Color] = [blue, .mint, .pink, .yellow, .purple, .cyan, .green, .red, .indigo]
        return colors[index] ?? defaults[index % defaults.count]
    }
    @State private var scroll = 0.0
    @State private var transpose = 0
    @State private var busy = false
    @State private var hovering = false
    @State private var status = uiText("Warte auf Musikdatei", "Waiting for a music file")
    @State private var error: String?
    @State private var showError = false
    @State private var showWarnings = false
    private let blue = Color(red: 0.30, green: 0.62, blue: 1)
    private let navy = Color(red: 0.075, green: 0.095, blue: 0.135)

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let song = result {
                        transport(song)
                        if rollOnly {
                            preview(song)
                        } else {
                            HStack(alignment: .top, spacing: 16) {
                                sidebar(song)
                                preview(song)
                            }
                            configuration
                            dropZone
                        }
                    } else {
                        dropZone
                        configuration
                        VStack(spacing: 10) {
                            Image(systemName: "music.note.list").font(.system(size: 35)).foregroundStyle(blue.opacity(0.65))
                            Text(uiText("Vom Retro-Format zur Piano-Roll", "From retro formats to piano roll")).font(.title2.bold())
                            Text(uiText("Tracker-Pattern extrahieren oder SID-Stimmen analysieren.", "Extract tracker patterns or analyse SID voices.")).foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity, minHeight: 215)
                    }
                }.padding(20)
            }.id(result == nil ? "empty" : (rollOnly ? "large" : "standard"))
            Divider()
            footer
        }
        .background(navy)
        .onReceive(pulse) { _ in tick() }
        .onDisappear { stop() }
        .alert(uiText("Hinweis", "Notice"), isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: { Text(error ?? "") }
        .sheet(isPresented: $showWarnings) {
            VStack(alignment: .leading, spacing: 14) {
                Text(uiText("Analysehinweise und Tracker-Formate", "Analysis notes and tracker formats")).font(.title2.bold())
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(Array((result?.warnings ?? []).enumerated()), id: \.offset) { entry in
                            Label(entry.element, systemImage: "info.circle").fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                HStack { Spacer(); Button(uiText("Schließen", "Close")) { showWarnings = false }.keyboardShortcut(.defaultAction) }
            }.padding(24).frame(width: 620, height: 390)
        }
    }

    private var header: some View {
        HStack(spacing: 13) {
            Image(systemName: "waveform.path.ecg").font(.system(size: 27, weight: .semibold)).foregroundStyle(blue)
                .frame(width: 56, height: 56).background(blue.opacity(0.15), in: RoundedRectangle(cornerRadius: 13))
            VStack(alignment: .leading, spacing: 4) {
                Text("Solar@uest").font(.system(size: 26, weight: .bold, design: .rounded))
                Text("RETRO MIDI CONVERTER   3.0 Beta 2").font(.system(size: 11, weight: .semibold, design: .monospaced)).tracking(1.7).foregroundStyle(blue)
            }
            Spacer()
            if result != nil {
                Button(rollOnly ? uiText("Gesamtansicht", "Full view") : uiText("Große Piano-Roll", "Large piano roll")) { rollOnly.toggle() }
            } else {
                Text("Solar@uest Music").font(.caption).foregroundStyle(.secondary)
            }
            Button { chooseFile() } label: { Label(uiText("Datei öffnen", "Open file"), systemImage: "folder") }.disabled(busy)
        }.padding(20)
    }
    private var dropZone: some View {
        VStack(spacing: 8) {
            Image(systemName: "music.note").font(.title).foregroundStyle(blue)
            Text(input?.lastPathComponent ?? "Musikmodul hier hineinziehen").font(.headline).lineLimit(1)
            Text("MOD · XM · S3M · IT · MED · SID / PSID / RSID").font(.caption).foregroundStyle(.secondary)
            Button(input == nil ? uiText("Datei auswählen", "Choose file") : uiText("Andere Datei auswählen", "Choose another file")) { chooseFile() }.disabled(busy)
        }.frame(maxWidth: .infinity, minHeight: input == nil ? 130 : 90)
            .background(blue.opacity(hovering ? 0.20 : 0.06), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(blue.opacity(hovering ? 1 : 0.45), style: StrokeStyle(lineWidth: 1.2, dash: [6])))
            .onDrop(of: [UTType.fileURL.identifier], isTargeted: $hovering) { providers in
                guard !busy, let provider = providers.first else { return false }
                _ = provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    guard let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                    DispatchQueue.main.async { load(url) }
                }
                return true
            }
    }
    private var configuration: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(uiText("KONVERTIERUNG", "CONVERSION")).font(.caption.weight(.semibold)).foregroundStyle(.secondary).tracking(1)
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 5) {
                    Toggle(uiText("Dauer automatisch", "Automatic duration"), isOn: $options.automatic).toggleStyle(.checkbox)
                    if options.automatic {
                        Text(result.map { timecode($0.duration) } ?? "Auto").monospacedDigit()
                    } else {
                        Stepper(value: $options.seconds, in: 1...1800) {
                            TextField("Sekunden", value: $options.seconds, format: .number).frame(width: 62)
                            Text("s")
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 5) {
                    Text(uiText("MIDI-Tempo (0 = Auto)", "MIDI tempo (0 = Auto)")).font(.caption)
                    Stepper(value: $options.bpm, in: 0...400) {
                        TextField("BPM", value: $options.bpm, format: .number).frame(width: 76)
                    }
                }
                VStack(alignment: .leading, spacing: 5) {
                    Text("Subsong · \(catalog?.subsongs ?? 0) erkannt").font(.caption)
                    if let info = catalog {
                        Picker("Subsong", selection: Binding(get: { options.song }, set: { n in
                            guard n != options.song, !busy else { return }
                            options.song = n
                            restoreEnd(n)
                            options.bpm = 0
                            shifts.removeAll()
                            transpose = 0
                            analyze()
                        })) {
                            ForEach(1...max(1,info.subsongs), id: \.self) { i in
                                Text("Nr. \(i)" + (i == info.selectedSong ? " · Standard" : "")).tag(i)
                            }
                        }.labelsHidden().frame(width: 145).disabled(info.subsongs == 1)
                    } else { Text(uiText("Datei öffnen", "Open file")).foregroundStyle(.secondary) }
                }
                Spacer()
                Toggle(uiText("SID-Rauschen einbeziehen", "Include SID noise"), isOn: $options.noise).toggleStyle(.checkbox)
            }
            HStack {
                Button(options.database.isEmpty ? uiText("Songlengths.md5 wählen", "Choose Songlengths.md5") : uiText("SID-Datenbank ändern", "Change SID database")) {
                    let panel = NSOpenPanel()
                    panel.allowsMultipleSelection = false
                    if panel.runModal() == .OK, let url = panel.url {
                        savedDatabase = url.path
                        options.database = url.path
                        if options.automatic { analyze() }
                    }
                }.help(options.database.isEmpty ? "Optionale lokale HVSC-Datenbank" : options.database)
                if !options.database.isEmpty {
                    Button(uiText("Ohne DB", "Clear DB")) {
                        savedDatabase = ""
                        options.database = ""
                        if options.automatic { analyze() }
                    }
                }
                Button(options.romFolder == nil ? uiText("ROM-Ordner (optional)", "ROM folder (optional)") : uiText("ROM-Ordner gesetzt", "ROM folder selected")) { chooseROM() }.help("Optionale eigene C64-ROMs für einzelne RSID-Titel")
                if options.romFolder != nil { Button(uiText("ROMs abwählen", "Clear ROMs")) { options.romFolder = nil } }
                Spacer()
                Button { analyze() } label: { Label(uiText("Analysieren", "Analyse"), systemImage: "waveform.badge.magnifyingglass") }.buttonStyle(.borderedProminent).disabled(input == nil || busy)
            }
        }.padding(14).background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 11)).disabled(busy)
    }
    private func rebuildGrid() {
        guard let song = result else { cachedGrid = nil; return }
        cachedGrid = BeatGrid(song, fixed: (resultOptions?.bpm ?? 0)>0)
        scroll = 0
        follow()
    }
    private func barIndex(_ t: Double) -> Int {
        guard let grid else { return 0 }
        return Int(floor((grid.beat(t)-grid.beat(anchor))/4 + 0.0000001))
    }
    private func gridBar(_ song: RetroSong) -> some View {
        let start = Int(scroll)
        let now = barIndex(position)
        let pulse = (grid?.beat(position) ?? 0) - (grid?.beat(anchor) ?? 0)
        let beat = 1+max(0,min(3,Int(floor(pulse-Double(now*4)+0.0000004))))
        return VStack(spacing:6) {
            HStack {
                Picker("Grid", selection:$divisions) {
                    Text("1/4").tag(4)
                    Text("1/8").tag(8)
                    Text("1/16").tag(16)
                    Text("1/32").tag(32)
                }.frame(width:123)
                Picker(uiText("Takte", "Bars"), selection:$bars) {
                    ForEach([1,2,4,8], id: \.self) { count in Text(String(count)).tag(count) }
                }.frame(width:102).onChange(of:bars) { _,_ in follow() }
                Spacer()
                Text("Takt \(now+1) · \(beat)").monospacedDigit().foregroundStyle(.cyan)
            }
            HStack {
                Button(uiText("Hier ist 1", "Set bar 1 here")) { anchor = position; scroll = 0 }.disabled(position >= song.duration)
                    .help("Takt 1 auf den Abspielkopf setzen. Vorlauf bleibt sichtbar.")
                Button(uiText("Ab Start", "From start")) { anchor = 0; scroll = 0; follow() }
                Spacer()
                Text("Takte \(start+1)–\(start+bars)").monospacedDigit()
            }
        }.font(.caption).controlSize(.small).disabled(busy)
    }
    private func sidebar(_ song: RetroSong) -> some View {
        VStack(alignment:.leading,spacing:10) {
            trackList(song)
            rack(song)
            tempoPanel(song)
            lengthPanel(song)
        }.frame(width:319)
    }

    private func tempoPanel(_ song: RetroSong) -> some View {
        let point = song.tempo(at: position)
        let rate = point?.bpm ?? 0
        let fixed = (resultOptions?.bpm ?? 0) > 0
        let applied = fixed ? song.bpm : song.midiRate(at: position)
        let uncertain = (point?.quality ?? 0) < 2
        let fallback = !fixed && song.tempoFallback
        let diff = (applied*100).rounded()/100 - (rate*100).rounded()/100
        return VStack(alignment:.leading,spacing:7) {
            HStack {
                Text(song.model > 0 ? uiText("SID · SCHÄTZUNG", "SID · ESTIMATE") : "TRACKER · BPM")
                Spacer()
                Text(fixed ? uiText("MIDI · FEST", "MIDI · FIXED") : (fallback ? uiText("MIDI · ERSATZ", "MIDI · FALLBACK") : "MIDI · AUTO"))
            }.font(.caption.bold()).foregroundStyle(.secondary)
            HStack {
                Text(rate > 0 ? String(format:"%.2f",rate) : "—")
                    .foregroundStyle(uncertain ? Color.orange : Color.mint)
                Spacer()
                Text(String(format:"%.2f",applied))
                    .foregroundStyle(fallback ? Color.orange : Color.white)
            }.font(.system(size:24,weight:.bold,design:.monospaced))
            Text(point?.detail ?? uiText("Keine Messung", "No measurement")).font(.caption)
            if fallback {
                Text(uiText("Kein stabiler Puls · 125 BPM als Ersatz", "No stable pulse · using 125 BPM")).font(.caption).foregroundStyle(.orange)
            } else if fixed {
                Text(uiText("Festes Tempo für Grid und Export", "Fixed tempo for grid and export")).font(.caption).foregroundStyle(.secondary)
            } else if uncertain {
                Text(uiText("Unsicher · stabiles Tempo beibehalten", "Uncertain · keeping stable tempo")).font(.caption).foregroundStyle(.orange)
            } else if abs(diff) >= 0.005 {
                Text(String(format:"Geglättet · MIDI %+.2f BPM",diff)).font(.caption).foregroundStyle(.secondary)
            } else {
                Text(uiText("Grid und MIDI synchron", "Grid and MIDI in sync")).font(.caption).foregroundStyle(.mint)
            }
            HStack {
                Menu(uiText("Verlauf", "Tempo history")) {
                    ForEach(song.tempos.indices, id: \.self) { i in
                        Button(song.tempos[i].title) { seek(song.tempos[i].start) }
                    }
                }.disabled(song.tempos.isEmpty)
                Button(uiText("Messwert fixieren", "Lock measured tempo")) {
                    let value = (rate*100).rounded()/100
                    options.bpm = value
                    resultOptions?.bpm = value
                    result?.bpm = value
                    rebuildGrid()
                }.disabled(rate < 20 || rate > 400 || resultOptions != options)
                    .help("Das aktuelle Messtempo für das gesamte Stück verwenden.")
            }.controlSize(.small)
            if fixed {
                Button(uiText("Zurück zu MIDI-Auto", "Reset MIDI to auto")) {
                    options.bpm = 0
                    resultOptions?.bpm = 0
                    result?.bpm = song.midiRate(at: 0)
                    rebuildGrid()
                }.controlSize(.small).disabled(resultOptions != options)
            }
        }.padding(12).background(Color.black.opacity(0.26), in: RoundedRectangle(cornerRadius: 9))
        .disabled(busy)
    }

    private func keyForEnd(_ number: Int) -> String {
        "RetroEnd.v1." + contentID + "." + String(number)
    }
    private func restoreEnd(_ number: Int) {
        let saved = UserDefaults.standard.double(forKey:keyForEnd(number))
        options.savedEnd = !contentID.isEmpty && saved >= 1 && saved <= 1800 ? saved : 0
    }
    private func setEnd(_ value: Double) {
        guard let song = result, !busy, !contentID.isEmpty else { return }
        let key = keyForEnd(song.selectedSong)
        if value > 0 {
            UserDefaults.standard.set(value,forKey:key)
        } else {
            UserDefaults.standard.removeObject(forKey:key)
        }
        options.automatic = true
        restoreEnd(song.selectedSong)
        analyze()
    }
    private func lengthPanel(_ song: RetroSong) -> some View {
        let knownEnd = song.source != "Limit"
        let custom = resultOptions?.automatic == true && (resultOptions?.savedEnd ?? 0) > 0
        let warning = ["Limit","Silence","Loop"].contains(song.source) && !custom
        let name = song.name.isEmpty ? (input?.lastPathComponent ?? "Musik") : song.name
        return VStack(alignment:.leading,spacing:7) {
            HStack {
                Text(name).font(.headline).lineLimit(1).help(name)
                Spacer()
                Text("\(song.selectedSong)/\(song.subsongs)").monospacedDigit()
            }
            HStack {
                Text(knownEnd ? "DAUER" : "ANALYSIERT BIS")
                Spacer()
                Text(knownEnd ? "RESTZEIT" : "SONGENDE")
            }.font(.caption.bold()).foregroundStyle(.secondary)
            HStack {
                Text(timecode(song.duration))
                Spacer()
                Text(knownEnd ? timecode(max(0,song.duration-position)) : "Offen")
                    .foregroundStyle(knownEnd ? Color.white : Color.orange)
            }.font(.system(size:19,weight:.semibold,design:.monospaced))
            ProgressView(value:min(position,song.duration),total:max(0.001,song.duration))
                .tint(warning ? Color.orange : blue)
            Text(custom ? "Ende für diesen Subsong gespeichert" : song.durationLabel)
                .font(.caption.bold()).foregroundStyle(warning ? Color.orange : Color.mint)
            HStack {
                Button(uiText("Ende hier", "Set end here")) { setEnd(position) }
                    .help("Abspielposition als Ende speichern und neu analysieren")
                    .disabled(position < 1 || contentID.isEmpty || resultOptions != options)
                if options.savedEnd > 0 {
                    Button(uiText("Ende löschen", "Clear end")) { setEnd(0) }
                }
                Spacer()
                Button(uiText("Hinweise", "Notes")) { showWarnings = true }
            }.controlSize(.small)
            HStack {
                Text(song.format).lineLimit(1)
                Spacer()
                Text(String(format:"Analyse %.2f s",analysisSeconds))
            }.font(.caption2).foregroundStyle(.secondary)
            if resultOptions != options { Text(uiText("Einstellungen geändert · neu analysieren", "Settings changed · analyse again")).font(.caption).foregroundStyle(.orange) }
        }.padding(12).background(Color.black.opacity(0.26),in:RoundedRectangle(cornerRadius:9))
        .disabled(busy)
    }
    private func trackList(_ song: RetroSong) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(uiText("MIDI-SPUREN", "MIDI TRACKS")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                Button(uiText("Alle", "All")) { enabled = Set(song.tracks.indices.filter { !song.tracks[$0].notes.isEmpty }) }
                Button(uiText("Keine", "None")) { enabled.removeAll() }
            }
            ScrollView {
                LazyVStack(spacing: 5) {
                    ForEach(song.tracks.indices, id: \.self) { i in
                        HStack {
                            Toggle(isOn: Binding(get: { enabled.contains(i) }, set: {
                                if $0 { enabled.insert(i) } else { enabled.remove(i) }
                            })) { EmptyView() }.labelsHidden().toggleStyle(.checkbox).disabled(song.tracks[i].notes.isEmpty)
                            Button {
                                focus = i; overview = false
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(song.tracks[i].name).font(.callout.bold()).foregroundStyle(ink(i))
                                    Text("\(song.tracks[i].notes.count) Noten").font(.caption2).foregroundStyle(.secondary)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }.contentShape(Rectangle()).buttonStyle(.plain).help("Spur einzeln anzeigen")
                            channelSwitch(i, solo: true)
                            channelSwitch(i, solo: false)
                        }.padding(9).background(focus == i ? ink(i).opacity(0.18) : .white.opacity(0.04), in: RoundedRectangle(cornerRadius: 7))
                    }
                }
            }.frame(height:CGFloat(min(4,song.tracks.count))*54)
        }.frame(width: 295).padding(12).background(.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 10)).disabled(busy)
    }
    private func lane(_ song: RetroSong, _ index: Int) -> some View {
        let track = song.tracks[index]
        let map = cachedGrid ?? BeatGrid(song, fixed: options.bpm > 0)
        let color = ink(index)
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(track.name).font(.callout.bold()).foregroundStyle(color)
                Text("\(track.notes.count) Noten").font(.caption).foregroundStyle(.secondary)
                Spacer()
                if overview {
                    Button(uiText("Einzeln", "Isolate")) { focus = index; overview = false }.controlSize(.small)
                }
            }
            PianoGrid(track:track, color:color, map:map, origin:map.beat(anchor),
                          startBar:Int(scroll), bars:bars, divisions:divisions,
                          position:position, compact:overview, seek:seek)
        }.padding(6)
        .background(color.opacity(index == focus ? 0.1 : 0.025), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(color.opacity(index == focus ? 0.8 : 0.2)))
        .contentShape(Rectangle()).onTapGesture { focus = index }
    }
    private func inspector(_ song: RetroSong, _ index: Int) -> some View {
        let shift = Binding<Int>(get: { shifts[index] ?? 0 }, set: { shifts[index] = $0 })
        let tint = Binding<Color>(get: { ink(index) }, set: { colors[index] = $0 })
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                ColorPicker(uiText("Spurfarbe", "Track colour"), selection: tint, supportsOpacity: false).labelsHidden().help(uiText("Spurfarbe ändern", "Change track colour"))
                Text(song.tracks[index].name).bold().foregroundStyle(ink(index))
                Spacer()
                Button("WAV") { exportAudio(.one(index)) }.disabled(resultOptions != options)
                Button(uiText("Einzel-MIDI", "Track MIDI")) { exportMidi(single: index) }
                    .disabled(song.tracks[index].notes.isEmpty || resultOptions != options)
            }
            HStack {
                Stepper("Spur: \(shift.wrappedValue) Halbtöne", value: shift, in: -48...48)
                Button("−12") { shift.wrappedValue = max(-48,shift.wrappedValue-12) }
                Button("+12") { shift.wrappedValue = min(48,shift.wrappedValue+12) }
                Button("Reset") { shifts[index] = 0; colors[index] = nil }
            }.controlSize(.small)
            sounds(song,index)
            Text("MIDI gesamt: \(shift.wrappedValue + transpose) Halbtöne · Audio bleibt im Original.")
                .font(.caption).foregroundStyle(.secondary)
        }.padding(10).background(Color.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 8))
        .disabled(busy)
    }
    private func preview(_ song: RetroSong) -> some View {
        let first = Double(barIndex(0))
        let last = Double(max(barIndex(0),barIndex(max(0,song.duration-0.00001))))
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Picker(uiText("Ansicht", "View"), selection: $overview) {
                    Text(uiText("Alle Spuren", "All tracks")).tag(true)
                    Text(uiText("Einzelspur", "Single track")).tag(false)
                }.pickerStyle(.segmented).labelsHidden().frame(width: 210)
                Spacer()
                Text((resultOptions?.bpm ?? 0) > 0 ? "4/4 · MIDI fest" : (song.tempoFallback ? "4/4 · MIDI-Ersatztempo" : "4/4 · MIDI-Auto")).font(.caption).foregroundStyle(.secondary)
            }
            gridBar(song)
            if last > first { Slider(value:$scroll,in:first...last, step:1).disabled(playing).accessibilityLabel(uiText("Erster sichtbarer Takt", "First visible bar")) }
            if song.tracks.indices.contains(focus) {
                if !rollOnly && song.tracks.count > 4 { inspector(song,focus) }
                if overview {
                    LazyVStack(spacing: 8) {
                        ForEach(song.tracks.indices, id: \.self) { i in
                            lane(song,i)
                        }
                    }
                } else {
                    lane(song,focus)
                }
            }

            if !rollOnly && song.tracks.count <= 4 && song.tracks.indices.contains(focus) { inspector(song,focus) }
            Text(uiText("Klick ins Taktlineal zum Springen · C3 = MIDI 60 · Raster ohne Quantisierung", "Click the ruler to seek · C3 = MIDI 60 · Grid without quantisation")).font(.caption2).foregroundStyle(.secondary)
        }.padding(12).frame(maxWidth: .infinity).background(.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 10))
    }
    private var footer: some View {
        HStack(spacing: 14) {
            if busy { ProgressView().controlSize(.small) }
            Text(status).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            Spacer()
            Stepper("Global: \(transpose)",value: $transpose,in: -48...48).fixedSize().disabled(busy)
            if let song = result, song.tracks.indices.contains(focus) { audioMenu(song) }
            Button { exportMidi() } label: { Label(uiText("MIDI exportieren", "Export MIDI"), systemImage: "square.and.arrow.down") }
                .buttonStyle(.borderedProminent).disabled(busy || enabled.isEmpty || resultOptions != options)
        }.padding(17)
    }
    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false; panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url { load(url) }
    }
    private func chooseROM() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false; panel.canChooseDirectories = true; panel.allowsMultipleSelection = false
        if panel.runModal() == .OK { options.romFolder = panel.url }
    }
    private func load(_ url: URL) {
        guard !busy else { return }
        shifts.removeAll(); colors.removeAll(); overview = true
        stop()
        player = nil
        catalog = nil
        contentID = ""
        options.savedEnd = 0
        options.model = 0
        options.automatic = true
        options.database = savedDatabase
        if savedDatabase.isEmpty {
            var dir = url.deletingLastPathComponent()
            for _ in 0..<8 {
                let paths = ["Songlengths.md5","DOCUMENTS/Songlengths.md5"]
                if let found = paths.map({ dir.appendingPathComponent($0).path }).first(where: { FileManager.default.isReadableFile(atPath: $0) }) {
                    options.database = found
                    break
                }
                if dir.path == "/" { break }
                dir.deleteLastPathComponent()
            }
        }
        rollOnly = false
        input = url; options.song = 0; options.bpm = 0; result = nil; resultOptions = nil; enabled.removeAll(); transpose = 0
        busy = true
        status = uiText("Lese Subsongs …", "Reading subsongs …")
        DispatchQueue.global(qos: .userInitiated).async {
            let probe = Result { () throws -> (RetroSong,String) in
                let info = try Engine.run(input: url, options: ConversionOptions(), other: ["--info"])
                let bytes = try Data(contentsOf:url, options:.mappedIfSafe)
                let digest = SHA256.hash(data:bytes).map { String(format:"%02x",$0) }.joined()
                return (info,digest)
            }
            DispatchQueue.main.async {
                busy = false
                do {
                    let (info,digest) = try probe.get()
                    contentID = digest
                    restoreEnd(info.selectedSong)
                    catalog = info
                    options.song = info.selectedSong
                    analyze()
                } catch { displayError(error) }
            }
        }
    }
    private func pinnedLength() -> [String] {
        guard let song = result, ["PSID","RSID"].contains(song.format) else { return [] }
        return ["--seconds",String(song.duration)]
    }
    private func displayError(_ e: Error) {
        status = uiText("Vorgang fehlgeschlagen", "Operation failed"); error = e.localizedDescription; showError = true
    }
    private func changeChip(_ model: Int) {
        guard let song = result, var settings = resultOptions, !busy, settings.model != model else { return }
        settings.model = model
        let muted = Set(song.tracks.indices.filter { mutes.contains($0) || (!solos.isEmpty && !solos.contains($0)) })
        render(settings, muted: muted, mix: (mutes,solos))
    }

    private func measure(_ song: RetroSong, input: URL, settings: ConversionOptions) {
        let token = UUID()
        meterID = token
        individual = [:]
        meterFailed = false
        guard song.model > 0 else { return }
        for i in song.tracks.indices {
            DispatchQueue.global(qos: .utility).async {
                let args = ["--seconds",String(song.duration),"--meter",String(i)]
                let measured = try? Engine.run(input: input, options: settings, other: args)
                DispatchQueue.main.async {
                    guard meterID == token else { return }
                    if let peaks = measured?.peaks.first {
                        individual[i] = peaks
                    } else { meterFailed = true }
                }
            }
        }
    }

    private func strip(_ title: String, _ color: Color, _ values: [Int], _ duration: Double, _ audible: Bool) -> some View {
        PeakStrip(label: title, tint: color, samples: values,
                  fraction: position / max(0.001,duration), gain: volume,
                  active: playing && audible)
    }

    private func rack(_ song: RetroSong) -> some View {
        VStack(spacing: 5) {
            HStack {
                Text(master.count == 1 ? "MONO · L = R" : "STEREO")
                Spacer()
                Text("PEAK · dBFS").foregroundStyle(.mint)
            }.font(.system(size:11,weight:.semibold,design:.monospaced))
            if song.model > 0 {
                Picker("SID", selection: Binding(get: { options.model }, set: { changeChip($0) })) {
                    Text("Auto").tag(0)
                    Text("6581").tag(6581)
                    Text("8580").tag(8580)
                }.pickerStyle(.segmented).disabled(busy)
                HStack {
                    Text("SID 1 · " + String(activeModel)).foregroundStyle(blue)
                    Spacer()
                    if meterFailed { Text(uiText("Einzelpegel fehlen", "No channel levels")).foregroundStyle(.orange) }
                    else if individual.count < song.tracks.count { Text(uiText("Messe Stimmen …", "Measuring voices …")) }
                }.font(.caption)
            }
            HStack(spacing:0) {
                Spacer().frame(width:72)
                ForEach(0..<6, id: \.self) { i in
                    Text(String(-60 + i*10)).frame(maxWidth:.infinity,alignment:.leading)
                }
                Text("0").frame(width: 12)
                Spacer().frame(width: 50)
            }.font(.system(size:9,design:.monospaced)).foregroundStyle(.secondary)
            if song.model > 0 {
                ForEach(song.tracks.indices, id: \.self) { i in
                    strip("S\(i/3+1) · V\(i%3+1)", ink(i), individual[i] ?? [], song.duration,
                          !mutes.contains(i) && (solos.isEmpty || solos.contains(i)))
                }
                Divider()
            }
            strip("MASTER L",.white,master.first ?? [],song.duration,true)
            strip("MASTER R",.white,master.last ?? [],song.duration,true)
        }.padding(12).background(Color(red:0.018,green:0.026,blue:0.037),in:RoundedRectangle(cornerRadius:9))
        .overlay(RoundedRectangle(cornerRadius:9).stroke(Color.white.opacity(0.12)))
        .help("Spitzenpegel des Vorschaumixes mit Abhörregler. SID-Einzelwerte aus Solo-Emulationen. Peak-Hold 1 s.")
    }

    private func transport(_ song: RetroSong) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Button { togglePlay() } label: {
                    Label(playing ? "Pause" : "Play", systemImage: playing ? "pause.fill" : "play.fill")
                        .frame(minWidth: 62)
                }.buttonStyle(.borderedProminent)
                Button { stop() } label: { Image(systemName: "stop.fill") }.help("Stopp und zurück zum Anfang")
                Slider(value: Binding(get: { position }, set: { seek($0) }),
                       in: 0...max(0.001,song.duration)).accessibilityLabel(uiText("Abspielposition", "Playback position"))
                Text(timecode(position) + (song.source == "Limit" ? " / Limit " : " / ") + timecode(song.duration))
                    .monospacedDigit().font(.callout)
                Image(systemName: "speaker.wave.2")
                Slider(value: $volume, in: 0...1).frame(width: 82)
                    .accessibilityLabel(uiText("Lautstärke", "Volume")).onChange(of: volume) { _, v in player?.volume = Float(v) }
                Button(uiText("Mix zurücksetzen", "Reset mix")) { remix([], []) }.disabled(mutes.isEmpty && solos.isEmpty)
            }
            HStack {
                Text("ORIGINAL · " + (solos.isEmpty ? "Mix" : "Solo") + "   /   S Solo   M Stumm")
                Spacer()
                Text(uiText("Häkchen wählen die MIDI-Spuren für Logic.", "Check the tracks to export to your DAW."))
            }.font(.caption).foregroundStyle(.secondary)
        }.padding(12).background(blue.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))
        .disabled(busy || player == nil)
    }
    private func timecode(_ seconds: Double) -> String {
        let ticks = Int(max(0, seconds) * 10)
        return String(format: "%02d:%02d.%d",ticks / 600,(ticks / 10) % 60,ticks % 10)
    }
    private func seek(_ seconds: Double) {
        guard let player else { return }
        position = min(max(0,seconds),player.duration)
        player.currentTime = position
        follow()
    }
    private func follow() {
        let now = barIndex(min(position,max(0,(result?.duration ?? 0)-0.00001)))
        if now < Int(scroll) || now >= Int(scroll)+bars {
            scroll = Double(max(barIndex(0),Int(floor(Double(now)/Double(bars)))*bars))
        }
    }
    private func stop() {
        player?.stop()
        player?.currentTime = 0
        playing = false
        position = 0
        scroll = Double(barIndex(0))
    }
    private func togglePlay() {
        guard let player else { return }
        if playing {
            player.pause()
            position = player.currentTime
            playing = false
        } else {
            if position >= player.duration - 0.001 { seek(0) }
            follow()
            playing = player.play()
            if !playing { displayError(RetroError.message("Audioausgabe konnte nicht gestartet werden.")) }
        }
    }
    private func tick() {
        guard playing, let player else { return }
        if player.isPlaying {
            position = min(player.currentTime,result?.duration ?? player.duration)
            follow()
        } else { stop() }
    }
    private func channelSwitch(_ i: Int, solo: Bool) -> some View {
        let selected = solo ? solos.contains(i) : mutes.contains(i)
        return Button(solo ? "S" : "M") {
            var m = mutes
            var s = solos
            if solo {
                if selected { s.remove(i) } else { s.insert(i); m.remove(i) }
            } else {
                if selected { m.remove(i) } else { m.insert(i); s.remove(i) }
            }
            remix(m,s)
        }.buttonStyle(.bordered).tint(selected ? (solo ? Color.orange : Color.red) : Color.gray)
            .help(solo ? "Solo" : uiText("Stummschalten", "Mute"))
    }
    private func remix(_ m: Set<Int>, _ s: Set<Int>) {
        guard let result, let settings = resultOptions, !busy else { return }
        let muted = Set(result.tracks.indices.filter { m.contains($0) || (!s.isEmpty && !s.contains($0)) })
        render(settings, muted: muted, mix: (m,s))
    }
    private func analyze() {
        guard input != nil, !busy else { return }
        if !options.automatic && !(1...1800).contains(options.seconds) {
            displayError(RetroError.message("Bitte 1 bis 1800 Sekunden wählen."))
            return
        }
        stop()
        player = nil
        cachedGrid = nil
        result = nil
        resultOptions = nil
        enabled.removeAll()
        solos.removeAll()
        mutes.removeAll()
        render(options, muted: [], mix: nil)
    }
    private func render(_ settings: ConversionOptions, muted: Set<Int>, mix: (Set<Int>,Set<Int>)?) {
        guard let input else { return }
        let exact = mix == nil ? [] : pinnedLength()
        let started = ProcessInfo.processInfo.systemUptime
        let resume = playing
        if playing { togglePlay() }
        busy = true
        status = mix == nil ? uiText("Analysiere und bereite Audio vor …", "Analysing and preparing audio …") : uiText("Berechne Monitormix …", "Rendering monitor mix …")
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = Result { () throws -> (RetroSong, Data) in
                let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
                defer { try? FileManager.default.removeItem(at: folder) }
                let wav = folder.appendingPathComponent("monitor.wav")
                let args = exact + ["--wave", wav.path] + muted.sorted().flatMap { ["--mute",String($0)] }
                let song = try Engine.run(input: input, options: settings, other: args)
                return (song, try Data(contentsOf: wav, options: .mappedIfSafe))
            }
            DispatchQueue.main.async {
                busy = false
                do {
                    let (song,data) = try outcome.get()
                    let audio = try AVAudioPlayer(data: data)
                    audio.volume = Float(volume)
                    guard audio.prepareToPlay() else { throw RetroError.message("Vorschau konnte nicht geladen werden.") }
                    if let mix {
                        mutes = mix.0
                        solos = mix.1
                    } else {
                        analysisSeconds = ProcessInfo.processInfo.systemUptime - started
                        cachedGrid = BeatGrid(song, fixed: settings.bpm > 0)
                        result = song
                        resultOptions = settings
                        enabled = Set(song.tracks.indices.filter { !song.tracks[$0].notes.isEmpty })
                        focus = enabled.min() ?? 0
                    }
                    master = song.peaks
                    activeModel = song.model
                    if mix == nil || resultOptions?.model != settings.model {
                        measure(song, input: input, settings: settings)
                    }
                    options.model = settings.model
                    resultOptions = settings
                    player = audio
                    if mix == nil { anchor = 0; scroll = 0; overview = true }
                    seek(position)
                    status = "\((result ?? song).tracks.reduce(0) { $0 + $1.notes.count }) Noten · Audio bereit"
                    if resume { togglePlay() }
                } catch { displayError(error) }
            }
        }
    }
    private func audioMenu(_ song: RetroSong) -> some View {
        Menu(uiText("WAV-Export", "Export WAV")) {
            Button(uiText("Alle Stimmen · je eine WAV", "All voices · one WAV each")) { exportAudio(.all) }
            Button(uiText("Aktive Spur · ", "Active track · ") + song.tracks[focus].name) { exportAudio(.one(focus)) }
            Button(uiText("Angehakte MIDI-Spuren als WAV", "Checked MIDI tracks as WAV")) { exportAudio(.checked) }.disabled(enabled.isEmpty)
            Button(uiText("Gesamtmix ohne Solo und Mute", "Full mix ignoring solo and mute")) { exportAudio(.mix) }
            Divider()
            if song.model > 0 {
                Button(uiText("SID-Klänge · Ausschnitte und Registerwerte", "SID sounds · excerpts and register values")) { exportAudio(.patches) }
            } else {
                if !song.xmp {
                    Button(uiText("Alle verwendeten Instrumente · je eine WAV", "Used instruments · one WAV each")) { exportAudio(.instruments) }
                }
                Button(uiText("PCM-Samplebank extrahieren", "Extract PCM samples")) { exportAudio(.samples) }
            }
        }.fixedSize().disabled(busy || resultOptions != options)
    }
    private func soundRow(_ item: RetroSound, allowExport: Bool) -> some View {
        HStack {
            Button(timecode(item.start)) { seek(item.start) }.monospacedDigit()
            Text(item.label).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
            Spacer()
            if allowExport, let slot = item.slot {
                Button("WAV") { exportAudio(.instrument(slot)) }.disabled(resultOptions != options)
            }
        }
    }

    private func sounds(_ song: RetroSong, _ index: Int) -> some View {
        let items: [RetroSound] = song.tracks[index].sounds.sorted { $0.start < $1.start }
        let title = song.model > 0 ? "SID-Klangvarianten" : "Instrumente"
        let allowExport = song.model == 0 && !song.xmp
        return DisclosureGroup("\(title) · \(items.count)") {
            ScrollView {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(items) { (item: RetroSound) in
                        soundRow(item, allowExport: allowExport)
                    }
                }
            }.frame(maxHeight: 140)
        }.font(.callout)
    }
    private func exportAudio(_ mode: BankMode) {
        guard let input, let song = result, let settings = resultOptions, settings == options, !busy else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = uiText("Zielordner wählen", "Choose destination")
        panel.message = uiText("Ein neuer Unterordner wird angelegt. MIDI-Transposition und Abhörlautstärke bleiben unberücksichtigt.", "Creates a subfolder. MIDI transposition and monitoring volume do not affect the audio.")
        guard panel.runModal() == .OK, let parent = panel.url else { return }
        let indices = enabled.sorted()
        busy = true
        status = uiText("WAV-Export läuft …", "Exporting WAV …")
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = Result {
                try Bank.write(mode, song, settings, input, parent, indices) { text in
                    DispatchQueue.main.async { status = text }
                }
            }
            DispatchQueue.main.async {
                busy = false
                switch outcome {
                case let .success(folder):
                    status = uiText("WAV-Export abgeschlossen", "WAV export complete")
                    NSWorkspace.shared.open(folder)
                case let .failure(e): displayError(e)
                }
            }
        }
    }
    private func exportMidi(single: Int? = nil) {
        let selected = single.map { Set([$0]) } ?? enabled
        guard let input, let settings = resultOptions, settings == options, !selected.isEmpty, !busy else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "mid") ?? .data]
        let suffix = (catalog?.subsongs ?? 1) > 1 ? "-Subsong-\(settings.song)" : ""
        panel.nameFieldStringValue = input.deletingPathExtension().lastPathComponent + suffix + (single.map { "-Spur-\($0+1)" } ?? "") + ".mid"
        guard panel.runModal() == .OK, let destination = panel.url else { return }
        guard input.resolvingSymlinksInPath().standardizedFileURL != destination.resolvingSymlinksInPath().standardizedFileURL else {
            displayError(RetroError.message("Die Originaldatei darf nicht überschrieben werden.")); return
        }
        busy = true; status = uiText("Erstelle MIDI-Datei …", "Creating MIDI file …")
        let extra = pinnedLength() + selected.sorted().flatMap { ["--shift",String($0),String(shifts[$0] ?? 0)] }
        let list = selected.sorted().map(String.init).joined(separator: ",")
        let semitones = transpose
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = Result {
                let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
                defer { try? FileManager.default.removeItem(at: folder) } // only our own temporary workspace
                let temp = folder.appendingPathComponent("export.mid")
                _ = try Engine.run(input: input, options: settings, other: ["--midi", temp.path, "--tracks", list, "--transpose", String(semitones)] + extra)
                let data = try Data(contentsOf: temp)
                try data.write(to: destination, options: .atomic)
            }
            DispatchQueue.main.async {
                busy = false
                switch outcome {
                case .success: status = uiText("MIDI exportiert: ", "MIDI exported: ") + destination.lastPathComponent
                    NSWorkspace.shared.activateFileViewerSelecting([destination])
                case let .failure(e): displayError(e)
                }
            }
        }
    }
}
