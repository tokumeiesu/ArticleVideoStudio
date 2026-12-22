"""Explicitly approved desktop OpenUtau build/install workflow; never launches host.
Run from cumulative package. All paths refer to local trusted user directories.
"""
import argparse, importlib.util, json, os, pathlib, platform, re, shutil, subprocess, tempfile
P=pathlib.Path(__file__).resolve().parent
ROOT=P.parent
TAG='0.1.565'
REMOTE='https://github.com/openutau/OpenUtau.git'
def module(name,path):
    spec=importlib.util.spec_from_file_location(name,path); m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m);return m
prep=module('avs_prepare',ROOT/'OpenUtauR128a/prepare.py')
worker=module('avs_worker',ROOT/'MidiR129a/openutau.py')

def hexid(value,n):
    if not re.fullmatch('[0-9a-fA-F]{'+str(n)+'}',value):raise ValueError('explicit reviewed hash required')
    return value.lower()
def rid():
    system={'Windows':'win','Linux':'linux','Darwin':'osx'}.get(platform.system())
    arch={'amd64':'x64','x86_64':'x64','arm64':'arm64','aarch64':'arm64'}.get(platform.machine().lower())
    if not system or not arch or 'android' in platform.platform().lower():raise ValueError('desktop x64/arm64 only')
    if hasattr(__import__('sys'),'getandroidapilevel'):raise ValueError('Android host unsupported')
    return system+'-'+arch

def tool(name):
    approved=os.environ.get('AVS_SETUP_'+name.upper())
    if approved:
        p=pathlib.Path(approved)
        if not p.is_absolute() or not p.is_file():raise ValueError('Invalid approved build tool: '+name)
        return str(p)
    return shutil.which(name) or name

def cmd(args,**kwargs):
    subprocess.run([str(x) for x in args],check=True,stdin=subprocess.DEVNULL,**kwargs)
def publish(args, cwd):
    # Persistent full text log, outside temporary source tree when called by AVS.
    log=pathlib.Path(os.environ.get('AVS_OPENUTAU_BUILD_LOG',str(cwd.parent/'publish.log')))
    log.parent.mkdir(parents=True,exist_ok=True)
    env=dict(os.environ, DOTNET_CLI_UI_LANGUAGE='en-US')
    with log.open('w',encoding='utf-8',errors='replace') as out:
        result=subprocess.run([str(x) for x in args],cwd=cwd,stdin=subprocess.DEVNULL,stdout=out,stderr=subprocess.STDOUT,env=env)
    if result.returncode:
        with log.open(encoding='utf-8',errors='replace') as inp:
            errors=list(dict.fromkeys(line.strip() for line in inp if re.search(r'\berror\b',line,re.I) and not re.search(r'^\s*0 Error',line,re.I)))
        detail='\n'.join(errors[:12]) or 'No compiler error line found; inspect complete log.'
        raise RuntimeError(f'OpenUtau publish exit {result.returncode}\n{detail}\nFull build log: {log}')

def fresh(path):
    path=path.absolute();worker.plain(path.parent)
    if os.path.lexists(path):raise FileExistsError(path)
    return path

def fetch(dest,commit):
    commit=hexid(commit,40);dest=fresh(dest)
    # Fixed remote and tag, no checkout until the fetched commit is independently approved.
    cmd([tool('git'),'init',dest]);cmd([tool('git'),'-C',dest,'-c','protocol.file.allow=never','fetch','--depth=1','--no-tags',REMOTE,'refs/tags/'+TAG+':refs/tags/'+TAG])
    actual=subprocess.check_output([tool('git'),'-C',str(dest),'rev-parse',TAG+'^{commit}'],text=True).strip()
    if actual!=commit:raise ValueError('upstream tag differs from reviewed commit; no checkout')
    cmd([tool('git'),'-C',dest,'-c','core.hooksPath='+str(dest/'no-hooks'),'checkout','--detach',commit]);return dest

def copy_reviewed(src,dst,*,voice=False):
    """Copy trusted local trees, reject links, collisions and executable voicebank payloads."""
    src=src.absolute();worker.plain(src)
    if not src.is_dir():raise ValueError('reviewed directory required')
    count=0;total=0;fold=set()
    for path,dirs,files in os.walk(src,followlinks=False,onerror=worker.walk_error):
        for name in sorted(dirs+files):
            p=pathlib.Path(path)/name;worker.plain(p);rel=p.relative_to(src); key=rel.as_posix().casefold()
            if key in fold or any(c in name for c in '\\:*?"<>|') or name.endswith((' ','.')) or name.split('.')[0].upper() in {'CON','PRN','AUX','NUL',*(f'COM{i}' for i in range(1,10)),*(f'LPT{i}' for i in range(1,10))}:raise ValueError('nonportable path')
            fold.add(key);out=dst/rel
            if p.is_dir():
                if out.exists() and not out.is_dir():raise ValueError('path collision')
                out.mkdir(exist_ok=True);continue
            if not p.is_file():raise ValueError('not regular file')
            if voice and p.suffix.lower() in {'.exe','.dll','.so','.dylib','.bat','.cmd','.ps1','.sh','.py','.js','.jar','.com','.msi','.scr','.vbs','.lnk'}:raise ValueError('executable voicebank payload rejected')
            total+=p.stat().st_size;count+=1
            if count>worker.MAX_FILES or total>worker.MAX_BYTES:raise ValueError('copy limit')
            if os.path.lexists(out):raise FileExistsError(out)
            shutil.copy2(p,out)

def require_host(bundle):
    host=bundle/'host'/('AvsOpenUtauHost.exe' if os.name=='nt' else 'AvsOpenUtauHost')
    worker.plain(host)
    if not host.is_file() or host.stat().st_size==0 or (os.name!='nt' and not os.access(host,os.X_OK)):raise ValueError('native host missing or not executable')

def build(dest,commit,checkout=None,banks=None,native=None):
    commit=hexid(commit,40);target=rid();dest=fresh(dest)
    if not pathlib.Path(tool('dotnet')).is_file() or not pathlib.Path(tool('git')).is_file():raise RuntimeError('Git and .NET 10 SDK required')
    dest.mkdir();source=checkout.absolute() if checkout else fetch(dest/'checkout',commit)
    prep.prepare(source,dest/'prepared',commit)
    bundle=dest/'candidate';bundle.mkdir();host=bundle/'host';host.mkdir();(bundle/'voicebanks').mkdir()
    publish([tool('dotnet'),'publish',dest/'prepared/AvsOpenUtauHost/AvsOpenUtauHost.csproj','-c','Release','-r',target,'--self-contained','true','-o',host,'--nologo','-v:minimal'],cwd=dest/'prepared')
    if native:copy_reviewed(native,host)
    if target=="win-x64" and not (host/"worldline.dll").is_file():raise RuntimeError("Worldline native library missing from publish output")
    # Preserve upstream license in candidate. Fail closed if not present.
    licenses=[p for p in (dest/'prepared').iterdir() if p.is_file() and p.name.lower() in {'license','license.md','license.txt'}]
    if not licenses:raise ValueError('upstream license missing')
    notice=host/'AVS-upstream-license';notice.mkdir()
    for p in licenses:shutil.copy2(p,notice/p.name)
    if banks:copy_reviewed(banks,bundle/'voicebanks',voice=True)
    (host/"avs-batch595.txt").write_text("AVS OpenUtau batch protocol 595\n",encoding="utf-8")
    require_host(bundle);sha=worker.seal(bundle)
    return {'candidate':str(bundle),'manifestSha256':sha,'commit':commit,'rid':target,'status':'review required; not installed or executed'}

def install(bundle,profile,expected):
    expected=hexid(expected,64);bundle=bundle.absolute();profile=profile.absolute();worker.plain(profile)
    if not profile.is_dir():raise ValueError('existing AVS runtime profile required')
    target=profile/'openutau';fresh(target)
    m=worker.verify(bundle,expected);require_host(bundle)
    # A lock serializes this manager's installs; no hostile concurrent file operations supported.
    lock=profile/'.avs-openutau-install.lock';lock.mkdir()
    try:
        fresh(target)
        with tempfile.TemporaryDirectory(prefix='.avs-ou-stage-',dir=profile) as tmp:
            stage=pathlib.Path(tmp)/'bundle';stage.mkdir()
            for folder in ('host','voicebanks'):
                (stage/folder).mkdir();copy_reviewed(bundle/folder,stage/folder,voice=folder=='voicebanks')
            shutil.copy2(bundle/'manifest.json',stage/'manifest.json')
            if worker.verify(stage,expected)!=m:raise ValueError('copied manifest mismatch')
            require_host(stage);fresh(target);stage.rename(target)
        return {'installed':str(target),'manifestSha256':expected,'status':'installed; paste approved hash in MIDI screen; actual synthesis untested'}
    finally:lock.rmdir()

def main():
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest='mode',required=True)
    b=sub.add_parser('build');b.add_argument('--work',type=pathlib.Path,required=True);b.add_argument('--commit',required=True);b.add_argument('--checkout',type=pathlib.Path);b.add_argument('--voicebanks',type=pathlib.Path);b.add_argument('--native',type=pathlib.Path)
    i=sub.add_parser('install');i.add_argument('--bundle',type=pathlib.Path,required=True);i.add_argument('--profile',type=pathlib.Path,required=True);i.add_argument('--sha256',required=True)
    v=sub.add_parser('verify');v.add_argument('--bundle',type=pathlib.Path,required=True);v.add_argument('--sha256',required=True)
    a=p.parse_args()
    if a.mode=='build':r=build(a.work,a.commit,a.checkout,a.voicebanks,a.native)
    elif a.mode=='install':r=install(a.bundle,a.profile,a.sha256)
    else:
        m=worker.verify(a.bundle.absolute(),hexid(a.sha256,64));require_host(a.bundle.absolute());r={'verified':True,'files':len(m['files']),'engine':m['engine'],'note':'integrity only, not functionality or provenance'}
    print(json.dumps(r,ensure_ascii=False,indent=2))
if __name__=='__main__':main()
