"""Compile the app's actual time mapping with lightweight fixtures on macOS."""
import pathlib, subprocess, tempfile
swift=(pathlib.Path(__file__).resolve().parents[1]/'App/RetroApp.swift').read_text()
grid=swift[swift.index('struct BeatGrid {'):swift.index('private struct PianoGrid:')]
with tempfile.TemporaryDirectory() as tmp:
    test=pathlib.Path(tmp)/'main.swift'
    test.write_text('''import Foundation
struct Point { let time: Double, micros: Double }
struct RetroSong { let bpm: Double, autoMap: [Point] }
''' + grid + '''
let song = RetroSong(bpm:125,autoMap:[Point(time:0,micros:500000),Point(time:2,micros:400000)])
let map = BeatGrid(song,fixed:false)
precondition(abs(map.beat(2)-4)<1e-8)
precondition(abs(map.seconds(8)-3.6)<1e-8)
let fixed = BeatGrid(song,fixed:true)
precondition(abs(fixed.seconds(4)-1.92)<1e-8)
for i in 0...4096 {
    let t = Double(i)/250
    precondition(abs(map.seconds(map.beat(t))-t)<1e-8)
}
print("Beat grid: PASS")
''')
    subprocess.run(['xcrun','swift',str(test)],check=True)
