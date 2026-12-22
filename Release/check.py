"""Validate the packaged Info.plist, ICNS structure and native executables."""
import sys, plistlib, subprocess, struct
from pathlib import Path

def check_icon(app):
    info=plistlib.loads((app/'Contents/Info.plist').read_bytes())
    if info.get('CFBundleIconFile') != 'SolarQuest.icns':
        raise ValueError('Missing Finder icon mapping')
    data=(app/'Contents/Resources/SolarQuest.icns').read_bytes()
    if data[:4]!=b'icns' or int.from_bytes(data[4:8],'big') != len(data):
        raise ValueError('Invalid ICNS')
    i=8
    types=set()
    while i<len(data):
        key,size=struct.unpack('>4sI',data[i:i+8])
        if size<8 or i+size>len(data):
            raise ValueError('Invalid ICNS element')
        types.add(key)
        i+=size
    if not {b'ic08',b'ic09',b'ic10'} <= types:
        raise ValueError('Expected 256, 512 and 1024 px icons')
    return info['CFBundleExecutable']

if __name__=='__main__':
    app=Path(sys.argv[1])
    main=check_icon(app)
    expected=Path(__file__).resolve().parents[1]/'App/Credits.html'
    if (app/'Contents/Resources/Credits.html').read_bytes()!=expected.read_bytes():
        sys.exit('About panel credits differ from App/Credits.html')
    paths=[app/'Contents/MacOS'/main,app/'Contents/Resources/retro-engine']
    libs=list((app/'Contents/Frameworks').glob('*.dylib'))
    if not libs: sys.exit('No embedded libraries')
    for f in paths+libs:
        subprocess.run(['lipo',str(f),'-verify_arch',sys.argv[2]],check=True)
        if f==paths[0]: continue
        lines=subprocess.check_output(['otool','-L',str(f)],text=True).splitlines()[1:]
        for line in lines[1 if f in libs else 0:]:
            dep=line.strip().split(' (compatibility')[0]
            if dep.startswith(('/usr/lib/','/System/Library/')): continue
            if dep.startswith('@loader_path/') and (f.parent/dep[13:]).resolve() in [x.resolve() for x in libs]: continue
            sys.exit('Unexpected library reference: '+dep)
    print('Finder icon, native CPU and embedded audio dependencies checked')
