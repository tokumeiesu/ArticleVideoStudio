"""Build-time acquisition of compatible Python torch wheels from public PyPI.
Supports an opt-in source cross-build fallback via torch_source500; no runtime-ready claims.
"""
import json, os, re, shutil, tempfile, urllib.request, zipfile, subprocess
from email.parser import BytesParser
from pathlib import Path
from urllib.parse import urlsplit
import torch_bundle498 as bundle
import torch_source500 as source

MODE_ENV='AVS_NEXT_ANDROID_TORCH_AUTO499'
META_LIMIT=32*1024**2

class Unavailable(Exception):
    pass

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,*args,**kwargs):
        raise ValueError('unexpected PyPI redirect')


def open_url(url):
    return urllib.request.build_opener(NoRedirect()).open(urllib.request.Request(url,headers={'User-Agent':'AVS-Next-Android-Torch/499','Accept-Encoding':'identity'}),timeout=20)


def catalog_json(name,version=None,*,opener=open_url):
    if not re.fullmatch(r'[a-z0-9][a-z0-9-]{0,79}',name) or version is not None and not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9.!+_-]{0,63}',version):raise ValueError('invalid PyPI identifier')
    url='https://pypi.org/pypi/'+name+('/'+version if version else '')+'/json'
    with opener(url) as src:
        if src.geturl()!=url:raise ValueError('unexpected metadata endpoint')
        raw=src.read(META_LIMIT+1)
    if len(raw)>META_LIMIT:raise ValueError('PyPI metadata size limit')
    return json.loads(raw)


def resolve(assets,fetch=catalog_json,*,local_torch=None):
    with bundle.helpers(assets) as c:
        from _avs_packaging_e11c.markers import default_environment
        t=bundle.TARGET
        env=default_environment();env.update(sys_platform='android',platform_system='Android',platform_machine='aarch64',python_version='3.14',python_full_version=t['python_full_version'],implementation_version=t['python_full_version'],platform_release='',platform_version='',os_name='posix',extra='')
        def choices(files,n,v):
            rows=[]
            for f in files:
                native=c.wheel494(f,n,v,t)
                w=native or (c.wheel493(f,n,v,env) if n!='torch' else None)
                if w:rows.append((w,'native' if native else 'pure'))
            return sorted(rows,key=lambda x:(x[1]!='pure',not any(tag.abi==t['abi'] for tag in c.parse_wheel_filename(x[0]['filename'])[3]),x[0]['filename']))
        catalog={};releases={}
        if local_torch is not None:
            d=bundle.descriptor(Path(local_torch),c)
            if d['name']!='torch' or d['kind']!='native':raise ValueError('source output is not native Python torch')
            with zipfile.ZipFile(local_torch) as z:
                items=[i for i in z.infolist() if i.filename.endswith('.dist-info/METADATA') and i.filename.count('/')==1]
                if len(items)!=1 or items[0].file_size>1024**2:raise ValueError('invalid source wheel metadata')
                m=BytesParser().parsebytes(z.read(items[0]))
            if c.canonicalize_name(m['Name'] or '')!='torch' or m['Version']!=d['version']:raise ValueError('source wheel metadata identity mismatch')
            meta=c.meta493(dict(requires_dist=m.get_all('Requires-Dist',[]),provides_extra=m.get_all('Provides-Extra',[]),requires_python=m['Requires-Python'] or ''))
            if not c.SpecifierSet(meta['requires_python']).contains(env['python_full_version'],prereleases=True):raise ValueError('source wheel Python mismatch')
            w={k:v for k,v in d.items() if k!='kind'};w['url']='local-source-wheel'
            v=d['version'];catalog['torch']=[v];releases['torch=='+v]=dict(wheel=w,**meta)
        for _ in range(512):
            try:
                found=c.solve493(['torch'],{},'0',catalog,releases,env,strict_fixed=True,require_complete=True)
            except c.Need493 as need:
                n,v=need.name,need.version;raw=fetch(n,v);info=raw['info']
                if c.canonicalize_name(info['name'])!=n:raise ValueError('PyPI package identity mismatch')
                if v is None:
                    if len(raw['releases'])>4096:raise ValueError('PyPI release catalog limit')
                    versions=[]
                    for ver,files in raw['releases'].items():
                        try:
                            obj=c.Version(ver)
                            if str(obj)==ver and not obj.is_prerelease and re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9.!+_-]{0,63}',ver) and choices(files,n,ver):versions.append(ver)
                        except ValueError:continue
                    catalog[n]=sorted(versions,key=c.Version,reverse=True)
                    if n=='torch' and not versions:raise Unavailable('No compatible Android CPython 3.14 ARM64 torch wheel on PyPI')
                else:
                    if str(c.Version(info['version']))!=v:raise ValueError('PyPI version identity mismatch')
                    options=choices(raw['urls'],n,v);meta=c.meta493(info)
                    if not c.SpecifierSet(meta['requires_python']).contains(env['python_full_version'],prereleases=True):options=[]
                    releases[n+'=='+v]=dict(wheel=options[0][0] if options else None,**meta)
                continue
            if found['issues']:raise Unavailable('Incomplete torch wheel closure: '+'; '.join(found['issues']))
            if not any(w['name']=='torch' for w in found['wheels']):raise ValueError('native torch not resolved')
            return found['wheels']
        raise ValueError('PyPI dependency metadata request limit')


def download(w,path,*,opener=open_url):
    url=w['url'];u=urlsplit(url)
    if u.scheme!='https' or u.netloc!='files.pythonhosted.org' or not u.path.startswith('/packages/') or u.query or u.fragment:raise ValueError('unexpected wheel origin')
    size=0
    with opener(url) as src,path.open('xb') as out:
        if src.geturl()!=url:raise ValueError('unexpected wheel endpoint')
        while chunk:=src.read(1024**2):
            size+=len(chunk)
            if size>w['size']:raise ValueError('wheel exceeds declared size')
            out.write(chunk)
    if size!=w['size'] or bundle.digest(path)!=w['sha256']:raise ValueError('wheel download hash/size mismatch')


def acquire(cache,assets,*,fetch=catalog_json,transfer=download,local_torch=None):
    wheels=resolve(assets,fetch,local_torch=local_torch);cache.mkdir(parents=True,exist_ok=True)
    # Content-addressed candidate. A changed catalog never overwrites an existing set.
    key=bundle.stable(wheels);dest=cache/key
    def checked(folder):
        if folder.is_symlink() or not folder.is_dir():raise ValueError('invalid wheel cache')
        lock=bundle.create_lock(folder,assets)
        expected=[{k:v for k,v in w.items() if k!='url'} for w in wheels]
        got=[{k:v for k,v in w.items() if k!='kind'} for w in lock['wheels']]
        if sorted(got,key=lambda w:w['name'])!=sorted(expected,key=lambda w:w['name']):raise ValueError('wheel cache identity mismatch')
        p=folder/'lock498.json'
        if (p.exists() or p.is_symlink()) and (p.is_symlink() or json.loads(p.read_text(encoding='utf8'))!=lock):raise ValueError('wheel cache lock mismatch')
        return lock
    if dest.exists() or dest.is_symlink():
        checked(dest)
        if not (dest/'lock498.json').is_file():raise ValueError('wheel cache lock missing')
        return dest/'lock498.json'
    stage=Path(tempfile.mkdtemp(prefix='.torch499-',dir=cache))
    try:
        for w in wheels:
            if w['url']=='local-source-wheel':
                if local_torch is None:raise ValueError('local wheel missing')
                shutil.copyfile(local_torch,stage/w['filename'])
            else:transfer(w,stage/w['filename'])
        lock=checked(stage)
        (stage/'lock498.json').write_text(json.dumps(lock,indent=2,sort_keys=True),encoding='utf8')
        try:stage.rename(dest)
        except OSError:
            if not dest.is_dir():raise
            checked(dest)
            if not (dest/'lock498.json').is_file():raise ValueError('wheel cache lock missing')
        return dest/'lock498.json'
    finally:shutil.rmtree(stage,ignore_errors=True)


def cache_root(root):
    root=Path(root).resolve()
    if (root.name=='Source' and root.parent.name=='android' and root.parents[1].name.startswith('Build-') and root.parents[2].name=='AVS-Next-Releases' and (root.parents[3]/'UniversalManager').is_dir()):
        return root.parents[3]/'UniversalManager/Toolchains/Next/AndroidTorch499'
    return root.parent/'RuntimeCache/AndroidTorch499'


def prepare(ctx,archive):
    # Explicit trusted local lock retains priority and its strict failure behavior.
    if os.environ.get(bundle.LOCK_ENV):return bundle.prepare(ctx,archive)
    mode=os.environ.get(MODE_ENV,'auto').lower()
    if mode not in ('auto','0','1'):raise ValueError('invalid '+MODE_ENV+' (auto, 0, 1)')
    if mode=='0':
        print('[INFO] Android torch auto acquisition disabled; runtime not provided')
        return None
    assets=ctx.source/'Flutter/assets/embedded_python';cache=cache_root(ctx.source)
    try:
        try:
            lock=acquire(cache,assets)
        except Unavailable:
            commit=source.approved_commit()
            if not commit:raise
            report=source.prepare(ctx,archive,commit,acquirer=acquire,cache=cache)
        else:report=bundle.stage(lock.resolve(),archive,assets)
    except (Unavailable,OSError,ValueError,KeyError,TypeError,RuntimeError,subprocess.CalledProcessError) as e:
        if mode=='1':raise RuntimeError('Android torch required but unavailable: '+str(e)) from e
        print('[WARN] Android Python torch not bundled; ComfyUI inference unavailable: '+str(e))
        return None
    print('[PASS] Android torch wheelhouse '+('source-built' if report.get('source_build') else 'auto acquired')+' and bundled; device import/inference NOT verified')
    return report
