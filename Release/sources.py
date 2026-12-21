"""Include exact Homebrew source archives, receipts, build recipes and notices."""
from pathlib import Path
import sys,subprocess as sp,shutil,json,hashlib,tarfile,zipfile,re

def out(*cmd):
    return sp.check_output(cmd,text=True).strip()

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
    cellar=Path(out('brew','--cellar')).resolve()
    index=[]
    packages={}
    for binary,source in json.loads(manifest.read_text()).items():
        name,version,*_=Path(source).resolve().relative_to(cellar).parts
        packages.setdefault((name,version),[]).append(binary)
    if not {'libsidplayfp','libopenmpt','libxmp'} <= {k[0] for k in packages}:
        sys.exit('Missing player library')
    for (name,version),binaries in sorted(packages.items()):
        keg=cellar/name/version
        dest=target/name/version
        dest.mkdir(parents=True)
        formula=json.loads(out('brew','info','--json=v2',name))['formulae'][0]
        stable=formula['versions']['stable']
        rev=formula['revision']
        if version != stable+('_'+str(rev) if rev else ''):
            sys.exit('Homebrew version mismatch: '+name+' '+version)
        recipe=keg/'.brew'/(name+'.rb')
        shutil.copy2(recipe,dest)
        shutil.copy2(keg/'INSTALL_RECEIPT.json',dest)
        sp.run(['brew','fetch','--build-from-source',name],check=True)
        src=Path(out('brew','--cache','--build-from-source',name).splitlines()[-1])
        digest=hashlib.sha256(src.read_bytes()).hexdigest()
        if digest!=formula['urls']['stable']['checksum']:
            sys.exit('Source checksum mismatch: '+name)
        shutil.copyfile(src,dest/src.name)
        # Keep externally fetched patches alongside the installed build recipe.
        for patch in re.findall(r'patch do(.*?)\n  end',recipe.read_text(),re.S):
            sha=re.search(r'sha256 "([a-f0-9]{64})"',patch)
            if not sha: sys.exit('Unverified external patch: '+name)
            digest_patch=sha.group(1)
            cache=Path(out('brew','--cache'))/'downloads'
            for item in cache.iterdir():
                if item.is_file() and item.stat().st_size<16000000 and hashlib.sha256(item.read_bytes()).hexdigest()==digest_patch:
                    shutil.copyfile(item,dest/(digest_patch+'.patch'))
                    break
            else: sys.exit('Patch not in cache: '+name)
        found=notices(src,dest)
        for doc in keg.iterdir():
            if doc.is_file() and doc.name.lower().startswith(('licen','copying','notice','copyright')):
                shutil.copyfile(doc,dest/doc.name)
                found=True
        if not found: sys.exit('No license found for '+name)
        index.append(dict(package=name,version=version,license=formula['license'],libraries=binaries,
                          sha256=digest,source=formula['urls']['stable']['url']))
    (target/'libraries.json').write_text(json.dumps(index,indent=2))
    (target/'README.txt').write_text(
        'SolarQuest source and build scripts: SolarQuest.tar.gz. See README.md and COPYING.\n'
        'Each library directory contains source, notices and Homebrew build recipe.\n'
        'Use the supplied recipes and rebuild with Xcode on the matching architecture.\n'
        'Paket.py rewrites dynamic paths and locally signs the copies. You can replace\n'
        'the libraries and rebuild. No warranty. See libraries.json for versions.\n')
if __name__=='__main__': collect(Path(sys.argv[1]),Path(sys.argv[2]))
