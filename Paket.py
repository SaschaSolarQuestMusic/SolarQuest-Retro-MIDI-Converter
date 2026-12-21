"""Private Audio-Bibliotheken für den lokalen Mac-Build kopieren."""
from pathlib import Path
import subprocess as sp
import shutil, sys, os, plistlib, json
app=Path(sys.argv[1]).resolve()
engine=app/'Contents/Resources/retro-engine'
libs=app/'Contents/Frameworks'
libs.mkdir(exist_ok=True)
known={}
def lines(*args):
    return sp.check_output(['otool',*args],text=True).splitlines()[1:]
def bundle(src,dst,parents=()):
    def expand(s):
        return Path(s.replace('@loader_path',str(src.parent)).replace('@executable_path',str(engine.parent)))
    paths=[expand(x.strip()[5:].split(' (offset')[0]) for x in lines('-l',src) if x.strip().startswith('path ')]
    paths+=list(parents)+[src.parent]
    deps=[x.strip().split(' (compatibility')[0] for x in lines('-L',src) if ' (compatibility' in x]
    flags=[]
    if src!=engine:
        flags=['-id','@rpath/'+dst.name]
        deps=deps[1:]
    for dep in dict.fromkeys(deps):
        if dep.startswith(('/System/Library/','/usr/lib/')): continue
        choices=[p/dep[7:] for p in paths] if dep.startswith('@rpath/') else [expand(dep)]
        source=next((x.resolve() for x in choices if x.is_absolute() and x.is_file()),None)
        if not source: sys.exit('Bibliothek fehlt: '+dep)
        out=libs/source.name
        if out not in known:
            known[out]=source
            shutil.copyfile(source,out)
            out.chmod(0o755)
            bundle(source,out,paths)
        elif known[out]!=source: sys.exit('Namenskonflikt: '+dep)
        new='@loader_path/'+('../Frameworks/' if src==engine else '')+out.name
        flags+=['-change',dep,new]
    if flags: sp.check_call(['install_name_tool',*flags,dst])
    sp.check_call(['codesign','--force','--sign','-',dst])
bundle(engine,engine)
plist=app/'Contents/Info.plist'
info=plistlib.loads(plist.read_bytes())
info['CFBundleIconFile']='SolarQuest.icns'
info.pop('CFBundleIconName',None)
plist.write_bytes(plistlib.dumps(info,fmt=plistlib.FMT_BINARY))
if os.getenv('SQ_MANIFEST'):
    Path(os.environ['SQ_MANIFEST']).write_text(json.dumps({x.name:str(y) for x,y in known.items()},indent=2))
sp.check_call(['codesign','--force','--sign','-',app])
