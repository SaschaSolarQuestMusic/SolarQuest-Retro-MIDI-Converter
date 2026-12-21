import array,json,pathlib,subprocess,sys,tempfile,wave
exe=pathlib.Path(sys.argv[1]).resolve()
source=pathlib.Path(__file__).resolve().parents[1]/'DemoFiles'
def run(src,*args):
    return json.loads(subprocess.check_output([exe,src,'--seconds', '2',*map(str,args)]))
with tempfile.TemporaryDirectory() as work:
    folder=pathlib.Path(work)
    mod=source/'Solar_Test.mod'
    xmp=subprocess.run([exe,mod,'--xmp','--info'],capture_output=True).returncode==0
    for kind in ['sid','mod','xm']:
        src=source/('Solar_Test.'+kind)
        for engine in ([[],['--xmp']] if xmp and kind!='sid' else [[]]):
            song=run(src,*engine)
            tracks=song['tracks']
            assert tracks[0]['sounds']
            print(kind,engine,tracks[0]['sounds'][0])
            lengths=set()
            for i,t in enumerate(tracks):
                path=folder/(kind+str(i)+str(bool(engine))+'.wav')
                args=sum([['--mute',str(j)] for j in range(len(tracks)) if j!=i],[])
                run(src,*engine,'--wave',path,*args)
                with wave.open(str(path)) as w:
                    lengths.add(w.getnframes())
                    samples=array.array('h',w.readframes(w.getnframes()))
                    assert (max(map(abs,samples))>10)==bool(t['notes']),(kind,engine,i)
            assert len(lengths)==1
        if kind!='sid' and (xmp or kind=='mod'):
            dest=folder/kind
            dest.mkdir()
            run(src,'--samples',dest)
            with wave.open(str(dest/'Sample-1.wav')) as w:
                assert w.getnframes()==64
                if kind=='mod':assert array.array('h',w.readframes(64)).tolist()==[x*256 for x in array.array('b',mod.read_bytes()[-64:])]
    # Split the original MOD demo between two instrument slots for the solo test.
    data=bytearray(mod.read_bytes())
    data[50:80]=data[20:50]
    data.extend(data[-64:])
    for row in [0,8]:data[1084+16*row+6]=32
    two=folder/'two.mod'
    two.write_bytes(data)
    for slot in [1,2]:
        path=folder/('slot'+str(slot)+'.wav')
        run(two,'--instrument',slot,'--wave',path)
        with wave.open(str(path)) as w:
            audio=array.array('h',w.readframes(w.getnframes()))
            assert max(audio)>50
            region=audio[45000:48000]
            assert (max(region)>50)==(slot==1)
    print('Stems, instrument isolation and sample data PASS. libxmp:',xmp)
