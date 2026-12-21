import array, json, pathlib, subprocess, sys, tempfile, wave
engine=pathlib.Path(sys.argv[1]).resolve()
files=pathlib.Path(__file__).resolve().parents[1]/'DemoFiles'
with tempfile.TemporaryDirectory() as tmp:
    folder=pathlib.Path(tmp)
    sid=files/'Solar_Test.sid'
    def run(src,*args):
        return json.loads(subprocess.check_output([engine,src,'--seconds','2',*map(str,args)]))
    def check(src,name,*args):
        path=folder/(name+'.wav')
        s=run(src,'--wave',path,*args)
        with wave.open(str(path)) as f:
            n=f.getnchannels()
            pcm=array.array('h',f.readframes(f.getnframes()))
            assert len(s['peaks'])==n
            for i,channel in enumerate(s['peaks']):
                samples=pcm[i::n]
                step=(1470 if src.suffix=='.sid' else 1600)
                assert [max(map(abs,samples[j:j+step])) for j in range(0,len(samples),step)]==channel
        return s
    for chip in [6581,8580]:
        song=check(sid,str(chip),'--model',chip)
        assert song['model']==chip
        for i in range(3):
            solo=check(sid,str(chip)+'-'+str(i),'--model',chip,'--mute',(i+1)%3,'--mute',(i+2)%3)
            assert run(sid,'--model',chip,'--meter',i)['peaks']==solo['peaks']
            assert max(solo['peaks'][0])>0
    data=bytearray(sid.read_bytes())
    data[119]=0x24
    tagged=folder/'tagged.sid'
    tagged.write_bytes(data)
    assert run(tagged,'--info')['model']==8580
    assert run(tagged,'--model',6581)['model']==6581
    assert subprocess.run([engine,sid,'--model','825'],capture_output=True).returncode!=0
    for kind in ['mod','xm']:
        s=check(files/('Solar_Test.'+kind),kind)
        assert len(s['peaks'])==2
    print('6581 / 8580, Auto, solo peaks and L/R PCM comparison PASS')
    # Route the existing demo through a fixed low-pass filter.
    data=bytearray(sid.read_bytes())
    init=bytes.fromhex('a9 30 8d 16 d4 a9 47 8d 17 d4 a9 1f 8d 18 d4')
    data[-5:-5]=init
    data[12:14]=(int.from_bytes(data[12:14],'big')+len(init)).to_bytes(2,'big')
    filtered=folder/'filtered.sid'
    filtered.write_bytes(data)
    for chip in [6581,8580]:
        check(filtered,'filter'+str(chip),'--model',chip)
    old,new=[(folder/('filter'+str(chip)+'.wav')).read_bytes()[44:] for chip in [6581,8580]]
    assert sum(x!=y for x,y in zip(old,new))>len(old)//4
    print('Filtered SID audio differs between chip models: PASS')
    data[5]=3
    data[122]=0x42
    multi=folder/'dual.sid'
    multi.write_bytes(data)
    stereo=check(multi,'dual')
    assert len(stereo['peaks'])==2 and stereo['peaks'][0]!=stereo['peaks'][1]
    print('Dual SID L/R: PASS')
