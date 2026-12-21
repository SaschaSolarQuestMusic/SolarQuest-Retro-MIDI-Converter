import json,sys,tempfile,pathlib,subprocess
exe=pathlib.Path(sys.argv[1]).resolve()
files=pathlib.Path(__file__).resolve().parents[1]/'DemoFiles'
def run(src,*args):
    return json.loads(subprocess.check_output([exe,src,'--seconds','4',*map(str,args)]))
with tempfile.TemporaryDirectory() as tmp:
    path=pathlib.Path(tmp)
    data=bytearray((files/'Solar_Test.mod').read_bytes())
    for row,v in [(3,150),(7,5)]:
        off=1084+16*row+14
        data[off:off+2]=bytes([15,v])
    src=path/'timing.mod';src.write_bytes(data)
    out=path/'manual.mid'
    s=run(src,'--bpm','127.35','--midi',out)
    print(s['tempos'])
    # ProTracker applies Fxx tempo after tick zero (360 ms + 20 ms).
    assert [t['bpm'] for t in s['tempos']]==[125,150,180]
    assert abs(s['tempos'][1]['start']-.38)<.002
    raw=out.read_bytes()
    i=raw.index(bytes.fromhex('ff5103'))+3
    assert abs(60000000/int.from_bytes(raw[i:i+3],'big')-127.35)<.001
    assert run(files/'Solar_Test.sid')['tempos'][0]['quality']==0
    assert run(files/'Solar_Test.xm')['tempos'][0]['quality']==3
    print('Tempo display, decimal MIDI and unknown SID pulse: PASS')
    # Parse tempo and note events to verify the exported time base.
    def parse(path):
        data=path.read_bytes()
        def var(i):
            v=0
            while True:
                v=(v<<7)|(data[i]&127);i+=1
                if data[i-1]<128:return v,i
        streams=[]
        p=14
        while p<len(data):
            size=int.from_bytes(data[p+4:p+8],'big')
            p+=8
            end=p+size
            tick=0
            events=[]
            while p<end:
                delta,p=var(p)
                tick+=delta
                status=data[p];p+=1
                if status==255:
                    kind=data[p];p+=1
                    length,p=var(p)
                    if kind==81:events.append((tick,int.from_bytes(data[p:p+length],'big')))
                    p+=length
                else:
                    if status&240==144:events.append(tick)
                    p+=2
            streams.append(events)
        return streams
    assert len(parse(out)[0])==1
    auto=run(src,'--midi',out)
    tracks=parse(out)
    assert [round(60000000/us,2) for _,us in tracks[0]]==[125,150,180]
    assert not auto['tempoFallback']
    timeline=[]
    t=0
    for i,(tick,us) in enumerate(tracks[0]):
        if i:t+=(tick-tracks[0][i-1][0])*tracks[0][i-1][1]/960e6
        assert abs(t-auto['autoMap'][i]['time'])<1e-8
        timeline.append((tick,t,us))
    for tick,note in zip(tracks[1],auto['tracks'][0]['notes']):
        origin,start,us=max(seg for seg in timeline if seg[0]<=tick)
        assert abs(start+(tick-origin)*us/960e6-note['start'])<.0003
    sid=run(files/'Solar_Test.sid','--midi',out)
    assert sid['tempoFallback'] and parse(out)[0]==[(0,480000)]
    print('MIDI time map, note timing, override and fallback: PASS')
