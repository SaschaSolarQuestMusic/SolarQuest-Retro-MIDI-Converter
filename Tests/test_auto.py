import json, hashlib, subprocess, sys, pathlib, tempfile, wave
engine=pathlib.Path(sys.argv[1]).resolve()
files=pathlib.Path(__file__).resolve().parents[1]/'DemoFiles'
def run(*args):
    return json.loads(subprocess.check_output([engine,*map(str,args)]))
with tempfile.TemporaryDirectory() as tmp:
    path=pathlib.Path(tmp)
    data=bytearray((files/'Solar_Test.sid').read_bytes())
    data[14:18]=bytes([0,10,0,3])
    sid=path/'multi.sid'
    sid.write_bytes(data)
    info=run(sid,'--info')
    assert (info['subsongs'],info['selectedSong'])==(10,3)
    db=path/'Songlengths.md5'
    db.write_text('[Database]\n'+hashlib.md5(data).hexdigest()+'='+' '.join('0:%02d.500'%i for i in range(1,11))+'\n')
    for i in [1,3,10]:
        wav=path/(str(i)+'.wav')
        s=run(sid,'--song',i,'--database',db,'--wave',wav)
        assert s['source']=='Database' and abs(s['duration']-i-.5)<.001,s['source']
        with wave.open(str(wav)) as w:assert abs(w.getnframes()/w.getframerate()-i-.5)<.002
    assert run(sid,'--database',db,'--seconds',2)['duration']==2
    for ext in ['mod','xm']:
        src=files/('Solar_Test.'+ext)
        assert run(src)['source']=='Tracker' and run(src)['duration']>run(src,'--seconds',1)['duration']
    print('10 subsongs, default 3, database, WAV, manual length, MOD/XM auto: PASS')
    # Stop the supplied test fixture by setting master volume to zero after 50 calls.
    data[-4:]=bytes.fromhex('e6 fb a5 fb c9 32 90 05 a9 00 8d 18 d4 60')
    sid.write_bytes(data)
    wav=path/'stop.wav'
    stopped=run(sid,'--wave',wav)
    assert stopped['source']=='Silence' and 2.8<stopped['duration']<3.2,stopped['duration']
    with wave.open(str(wav)) as w:assert abs(w.getnframes()/w.getframerate()-stopped['duration'])<.002
    print('SID gate inactivity and trimmed WAV: PASS')
