import plistlib,struct,sys,tempfile
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'Release'))
from check import check_icon
with tempfile.TemporaryDirectory() as work:
    app=Path(work)
    r=app/'Contents/Resources'
    r.mkdir(parents=True)
    plist=plistlib.loads((Path(__file__).resolve().parents[1]/'App/Info.plist').read_bytes())
    plist['CFBundleExecutable']='SolarQuest'
    q=app/'Contents/Info.plist'
    q.write_bytes(plistlib.dumps(plist))
    def icon(keys):
        data=b''.join(struct.pack('>4sI',k,9)+b'x' for k in keys)
        (r/'SolarQuest.icns').write_bytes(struct.pack('>4sI',b'icns',len(data)+8)+data)
    keys=[b'ic08',b'ic09',b'ic10']
    icon(keys)
    assert check_icon(app)=='SolarQuest'
    for k in keys:
        icon([a for a in keys if a!=k])
        try: check_icon(app)
        except ValueError: pass
        else: raise AssertionError('missing size accepted')
    icon(keys)
    del plist['CFBundleIconFile']
    q.write_bytes(plistlib.dumps(plist))
    try: check_icon(app)
    except ValueError: pass
    else: raise AssertionError('missing metadata accepted')
print('Icon reference and ICNS structure tests passed')
