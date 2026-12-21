"""Check the same fractional endpoint across preview, WAV solo and MIDI analysis."""
import json, pathlib, subprocess, sys, tempfile, wave
exe=pathlib.Path(sys.argv[1]).resolve()
source=pathlib.Path(__file__).resolve().parents[1]/'DemoFiles'
with tempfile.TemporaryDirectory() as tmp:
    for ext in ['sid','mod','xm']:
        src=source/('Solar_Test.'+ext)
        def run(*args):
            return json.loads(subprocess.check_output([exe,src,'--song','1','--seconds','1.235','--bpm','114.98',*map(str,args)]))
        for mode in ['preview','solo','midi']:
            path=pathlib.Path(tmp)/(ext+mode+('.mid' if mode=='midi' else '.wav'))
            if mode=='midi':
                song=run('--midi',path)
                midi=path.read_bytes()
                i=midi.index(bytes.fromhex('ff5103'))+3
                assert abs(60000000/int.from_bytes(midi[i:i+3],'big')-114.98)<.001
            else:
                flags=[] if mode=='preview' else ['--mute','1','--mute','2']
                song=run('--wave',path,*flags)
                with wave.open(str(path)) as f:assert abs(f.getnframes()/f.getframerate()-1.235)<.001
            assert abs(song['duration']-1.235)<.001
            assert all(n['end']<=1.236 for t in song['tracks'] for n in t['notes'])
        print(ext,'fractional endpoint and 114.98 BPM: PASS')
