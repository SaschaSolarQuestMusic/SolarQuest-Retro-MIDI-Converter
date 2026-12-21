"""Preview regression checks using only the supplied fixtures."""
import array, json, pathlib, subprocess, sys, tempfile, wave
root = pathlib.Path(__file__).resolve().parents[1]
engine = pathlib.Path(sys.argv[1]).resolve()
with tempfile.TemporaryDirectory() as work:
    folder=pathlib.Path(work)
    for ext,voices in [('mod',4),('xm',4),('sid',3)]:
        src=root/'DemoFiles'/('Solar_Test.'+ext)
        def preview(mutes):
            dest=folder/(ext+str(len(mutes))+'.wav')
            cmd=[engine,src,'--wave',dest,'--seconds','2']
            for i in mutes:cmd+=['--mute',str(i)]
            song=json.loads(subprocess.check_output(cmd))
            with wave.open(str(dest)) as f:
                assert f.getnchannels()==(1 if ext=='sid' else 2)
                assert abs(f.getnframes()/f.getframerate()-song['duration'])<.002
                pcm=array.array('h',f.readframes(f.getnframes()))
                return sum(x*x for x in pcm)/len(pcm)
        full=preview([])
        solo=preview(range(1,voices))
        off=preview(range(voices))
        print(ext,'mean square (full,solo,off)',full,solo,off)
        assert full>0 and solo>0 and abs(full-solo)>full*.01 and off==0
    # Change effect columns on a copy of the supplied MOD.
    data=bytearray((root/'DemoFiles/Solar_Test.mod').read_bytes())
    for row,cmd,value in [(0,4,0x47),(1,7,0x48),(4,3,8),(8,14,0xd2),(9,14,0xc3)]:
        i=1084+row*16+2
        data[i]=(data[i]&240)|cmd
        data[i+1]=value
    src=folder/'effects.mod'
    src.write_bytes(data)
    dst=folder/'check.mid'
    song=json.loads(subprocess.check_output([engine,src,'--midi',dst,'--tracks','0']))
    notes=song['tracks'][0]['notes']
    print('MOD effects',notes)
    assert len(notes)==2 and abs(notes[1]['start']-1)<.003 and abs(notes[1]['end']-1.14)<.003
    midi=dst.read_bytes()
    assert midi.count(bytes([0xe0]))>6 and midi.count(bytes([0xb0,11]))>4
    print('Monitor, MOD portamento, delay, cut, pitch bend and expression: PASS')
