"""Include verified native dependency sources and licence files."""
import os
from pathlib import Path
import sys,subprocess as sp,shutil,json,hashlib,tarfile,zipfile,re

def notices(archive,folder):
    pattern=r'^(license|licence|copying|copyright|notice|authors|patents)([._-].*)?$'
    found=False
    with (zipfile.ZipFile(archive) if zipfile.is_zipfile(archive) else tarfile.open(archive)) as f:
        for i,item in enumerate(f.infolist() if isinstance(f,zipfile.ZipFile) else f):
            z=isinstance(item,zipfile.ZipInfo)
            if not z and not item.isfile(): continue
            name=Path(item.filename if z else item.name).name
            if not re.match(pattern,name,re.I): continue
            data=f.read(item) if z else f.extractfile(item).read()
            (folder/(str(i)+'-'+name)).write_bytes(data)
            if name.lower().startswith(('licen','copying','copyright')): found=True
    return found

def collect(manifest,target):
    target.mkdir()
    sp.run(['git','archive','--format=tar.gz','--prefix=SolarQuest/','-o',str(target/'SolarQuest.tar.gz'),'HEAD'],check=True)
    prefix=Path(os.environ['RETRO_PREFIX']).resolve()
    libs=json.loads(manifest.read_text())
    rows=[]
    for line in Path('Release/libraries.tsv').read_text().splitlines():
        name,version,license,sha,url=line.split()
        lib=(prefix/'lib'/(name+'.dylib')).resolve(strict=True)
        if Path(libs.pop(lib.name)).resolve()!=lib: sys.exit('Unexpected library: '+name)
        source=prefix/'sources'/url.split('/')[-1]
        if hashlib.sha256(source.read_bytes()).hexdigest()!=sha: sys.exit('Source mismatch: '+name)
        dest=target/name
        dest.mkdir()
        shutil.copyfile(source,dest/source.name)
        if not notices(source,dest): sys.exit('Missing licence: '+name)
        rows.append(dict(package=name,version=version,license=license,sha256=sha,source=url,library=lib.name))
    if libs: sys.exit('Unaccounted libraries: '+str(list(libs)))
    (target/'libraries.json').write_text(json.dumps(rows,indent=2))
    (target/'README.txt').write_text(
        'SolarQuest source and build scripts: SolarQuest.tar.gz. See README.md and COPYING.\n'
        'For the native libraries see Release/native.sh and Release/libraries.tsv inside the project.\n'
        'Set RETRO_PREFIX to an empty absolute path in a temporary directory, run bash Release/native.sh,\n'
        'then bash DMG.command on the target Mac. Sources and notices are included per library.\n'
        'Paket.py rewrites dynamic paths and locally signs the copies. Replace libraries and rebuild as needed.\n')
if __name__=='__main__': collect(Path(sys.argv[1]),Path(sys.argv[2]))
