#!/usr/bin/env python3
"""Original generated fixtures; no copyrighted music."""
import json, tempfile, subprocess, pathlib, struct, sys
engine=pathlib.Path(sys.argv[1]).resolve()
def make_mod(path):
    d=bytearray(1084+1024+64)
    d[:13]=b'Solar Test 01'
    d[20:24]=b'Test'
    d[42:44]=struct.pack('>H',32)
    d[45]=64
    d[48:50]=struct.pack('>H',1)
    d[950]=1; d[1080:1084]=b'M.K.'
    def cell(row,ch,period,ins=1,fx=0,param=0):
        i=1084+(row*4+ch)*4
        d[i:i+4]=bytes([(ins&0xf0)|((period>>8)&15),period&255,((ins&15)<<4)|fx,param])
    cell(0,0,428);cell(4,0,381);cell(8,0,339)
    cell(0,1,856);cell(8,1,762)
    cell(12,0,0,0,0xD,0)
    d[-64:]=bytes((i*4)%256 for i in range(64))
    path.write_bytes(d)
def make_xm(path):
    h=bytearray(336)
    h[:17]=b'Extended Module: '
    h[17:30]=b'Solar XM Test'
    h[37]=26
    h[38:53]=b'SolarQuest Test'
    struct.pack_into('<H',h,58,0x0104)
    struct.pack_into('<I',h,60,276)
    struct.pack_into('<8H',h,64,1,0,4,1,1,1,6,125)
    pattern=bytearray(16*4*5)
    for row,ch,note in [(0,0,49),(4,0,51),(8,0,53),(0,1,37),(8,1,39)]:
        i=(row*4+ch)*5
        pattern[i:i+2]=bytes([note,1])
    pattern[(12*4)*5]=97
    inst=bytearray(263)
    struct.pack_into('<I',inst,0,263);inst[4:8]=b'Test'
    struct.pack_into('<H',inst,27,1);struct.pack_into('<I',inst,29,40)
    sample=bytearray(40)
    struct.pack_into('<III',sample,0,64,0,0)
    sample[12]=64;sample[15]=128;sample[18:22]=b'Test'
    path.write_bytes(h+struct.pack('<IBHH',9,0,16,len(pattern))+pattern+inst+sample+bytes([4]*64))
def make_sid(path):
    # PSID v2 PAL; original machine code gates C-ish note on each voice.
    # init sets freq, waveform/gate, sustain; play changes freq every call.
    h=bytearray(124); h[:4]=b'PSID'
    for off,value in [(4,2),(6,124),(8,0x1000),(10,0x1000),(14,1),(16,1),(118,4)]:
        h[off:off+2]=struct.pack('>H',value)
    h[22:22+len(b'Solar SID Test')]=b'Solar SID Test'
    # LDA #imm; STA abs; RTS
    code=bytearray()
    for voice,word in enumerate([7493,9439,11227]):
        for offset,value in [(0,word&255),(1,word>>8),(4,0x21),(5,0),(6,0xf0)]:
            addr=0xd400+voice*7+offset
            code.extend([0xa9,value,0x8d,addr&255,addr>>8])
    code.extend([0xa9,15,0x8d,0x18,0xd4,0x60])
    play=0x1000+len(code)
    h[12:14]=struct.pack('>H',play)
    code.extend([0xee,0x00,0xd4,0x60]) # INC $D400; RTS
    path.write_bytes(h+code)
def midi_info(data):
    assert data[:4]==b'MThd' and struct.unpack('>I',data[4:8])[0]==6
    fmt,count,ppq=struct.unpack('>HHH',data[8:14])
    assert fmt==1 and ppq==960
    p=14; notes=[]
    def vlq(block,pos):
        x=0
        for _ in range(4):
            k=block[pos];pos+=1;x=(x<<7)|(k&127)
            if k<128:return x,pos
        raise AssertionError('bad vlq')
    for _ in range(count):
        assert data[p:p+4]==b'MTrk'
        n=struct.unpack('>I',data[p+4:p+8])[0];b=data[p+8:p+8+n];p+=8+n
        t=0;q=0; ons=[]
        while q<len(b):
            dt,q=vlq(b,q);t+=dt;status=b[q];q+=1
            if status==255:
                kind=b[q];q+=1;l,q=vlq(b,q);q+=l
                if kind==47:assert q==len(b)
            else:
                x,y=b[q:q+2];q+=2
                if status&0xf0==0x90 and y: ons.append((t,x,y))
        notes.append(ons)
    assert p==len(data)
    return notes
with tempfile.TemporaryDirectory() as tmp:
    p=pathlib.Path(tmp);mod=p/'fixture.mod';make_mod(mod);out=p/'out.mid'
    run=lambda *a: subprocess.run([str(engine),*map(str,a)],check=True,capture_output=True,text=True)
    s=json.loads(run(mod,'--seconds',10,'--midi',out).stdout)
    print('MOD tracks:',[(t['name'],[(n['pitch'],round(n['start'],3)) for n in t['notes']]) for t in s['tracks']])
    assert len(s['tracks'])==4 and len(s['tracks'][0]['notes'])==3 and len(s['tracks'][1]['notes'])==2
    assert [n['pitch'] for n in s['tracks'][0]['notes']]==[60,62,64] or [n['pitch'] for n in s['tracks'][0]['notes']]==[48,50,52],s['tracks'][0]
    assert abs(s['tracks'][0]['notes'][1]['start']-0.48)<0.02
    a=midi_info(out.read_bytes());assert len(a)==3 and len(a[1])==3 and len(a[2])==2
    run(mod,'--seconds',10,'--tracks','0','--transpose',12,'--midi',out)
    b=midi_info(out.read_bytes());assert len(b)==2 and b[1][0][1]==a[1][0][1]+12
    run(mod,'--midi',out,'--tracks','1,0','--shift',1,-12,'--transpose',1)
    shifted=midi_info(out.read_bytes())
    assert shifted[1][0][1]==a[2][0][1]-11 and shifted[2][0][1]==a[1][0][1]+1
    print('Independent channel transposition: PASS')
    xm=p/'fixture.xm';make_xm(xm)
    xs=json.loads(run(xm,'--seconds',10,'--midi',out).stdout)
    assert [n['pitch'] for n in xs['tracks'][0]['notes']]==[60,62,64]
    assert len(midi_info(out.read_bytes()))==3
    print('XM conversion: PASS')
    bad=p/'bad';bad.write_bytes(b'PSID')
    assert subprocess.run([str(engine),str(bad)],capture_output=True).returncode!=0
    assert subprocess.run([str(engine),str(mod),'--seconds','nan'],capture_output=True).returncode!=0
    before=mod.read_bytes()
    assert subprocess.run([str(engine),str(mod),'--midi',str(mod)],capture_output=True).returncode!=0
    assert mod.read_bytes()==before
    sid=p/'test.sid';make_sid(sid)
    result=subprocess.run([str(engine),str(sid),'--seconds','2','--midi',str(out)],capture_output=True,text=True)
    if '--require-sid' in sys.argv:
        assert result.returncode==0,result.stderr
        song=json.loads(result.stdout);assert len(song['tracks'])==3 and all(t['notes'] for t in song['tracks'])
        assert len(midi_info(out.read_bytes()))==4
        print('SID emulator integration: PASS')
    else:
        print('SID emulator integration not required:',result.returncode,result.stderr.strip())
    print('MOD, MIDI structure, selection, transposition, error paths: PASS')
