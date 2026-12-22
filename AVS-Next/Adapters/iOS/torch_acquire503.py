"""iPhoneOS Python torch dependency acquisition at build time, not device execution.
Uses the shared mobile resolver; only public PyPI and verified wheel bytes.
Unsupported native layouts fail closed without altering the existing Python stage.
"""
import json, os, re, shutil, sys, tempfile, urllib.request, subprocess
from pathlib import Path
from contextlib import contextmanager
import ios_native496 as native
import ios_python_bundle as legacy
import torch_framework504 as relocation
import torch_source505 as source505

MODE='AVS_NEXT_IOS_TORCH_AUTO503'

class Unavailable(ValueError): pass
class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,*args,**kwargs):raise ValueError('unexpected PyPI redirect')

def catalog(name,version=None):
    if not re.fullmatch(r'[a-z0-9][a-z0-9-]{0,79}',name) or (version is not None and not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9.!+_-]{0,63}',version)):raise ValueError('invalid PyPI identifier')
    url='https://pypi.org/pypi/'+name+('/'+version if version else '')+'/json'
    with urllib.request.build_opener(NoRedirect()).open(url,timeout=20) as r:
        if r.geturl()!=url:raise ValueError('unexpected PyPI endpoint')
        data=r.read(32*1024**2+1)
    if len(data)>32*1024**2:raise ValueError('PyPI catalog size limit')
    return json.loads(data)

@contextmanager
def helpers(assets):
    native.packaging(assets) # verifies the vendored parser
    old=sys.path[:];sys.path[:0]=[str(assets),str(assets/'Packaging-E11c-25.0.zip')]
    try:
        import comfy_native495 as c
        yield c
    finally:sys.path[:]=old

def target():
    py=list(map(int,legacy.VERSION.split('.')[:2]))
    return dict(os='ios',arch='arm64_iphoneos',minimum=[16,0],python=py,abi='cp'+''.join(map(str,py)),python_full_version=legacy.VERSION,policy='signed-build-required')

def resolve(assets,fetch=catalog,*,local=None):
    with helpers(assets) as c:
        from _avs_packaging_e11c.markers import default_environment
        t=target();env=default_environment();env.update(sys_platform='ios',platform_system='iOS',platform_machine='arm64',python_version='.'.join(map(str,t['python'])),python_full_version=legacy.VERSION,implementation_name='cpython',implementation_version=legacy.VERSION,platform_python_implementation='CPython',platform_release='16.0',platform_version='',os_name='posix',extra='')
        def choices(files,n,v):
            rows=[]
            for f in files:
                w=c.wheel494(f,n,v,t);pure=c.wheel493(f,n,v,env) if n!='torch' else None
                if w or pure:rows.append((pure or w, bool(pure)))
            return sorted(rows,key=lambda x:(not x[1],not any(tag.abi==t['abi'] for tag in c.parse_wheel_filename(x[0]['filename'])[3]),x[0]['filename']))
        catalogs={};releases={}
        if local is not None:
            row,meta=local;v=row['version'];catalogs['torch']=[v];releases['torch=='+v]=dict(wheel=row,**meta)
        for _ in range(512):
            try:found=c.solve493(['torch'],{},'0',catalogs,releases,env,strict_fixed=True,require_complete=True)
            except c.Need493 as need:
                n,v=need.name,need.version;raw=fetch(n,v);info=raw['info']
                if c.canonicalize_name(info['name'])!=n:raise ValueError('PyPI package identity mismatch')
                if v is None:
                    if len(raw['releases'])>4096:raise ValueError('PyPI release catalog limit')
                    versions=[]
                    for ver,files in raw['releases'].items():
                        try:
                            obj=c.Version(ver)
                            if str(obj)==ver and not obj.is_prerelease and choices(files,n,ver):versions.append(ver)
                        except ValueError:continue
                    catalogs[n]=sorted(versions,key=c.Version,reverse=True)
                    if n=='torch' and not versions:raise Unavailable('No compatible iPhoneOS Python torch wheel on PyPI')
                else:
                    if str(c.Version(info['version']))!=v:raise ValueError('PyPI version identity mismatch')
                    options=choices(raw['urls'],n,v);meta=c.meta493(info)
                    if not c.SpecifierSet(meta['requires_python']).contains(legacy.VERSION,prereleases=True):options=[]
                    releases[n+'=='+v]=dict(wheel=options[0][0] if options else None,**meta)
                continue
            if found['issues'] or not any(w['name']=='torch' for w in found['wheels']):raise Unavailable('incomplete iOS torch dependency closure')
            return dict(target=t,wheels=found['wheels'],metadata=found['metadata'],closure_id=c.stable493([t,found['wheels'],found['metadata']]))
        raise ValueError('PyPI dependency metadata request limit')

def cache_root(root):
    root=Path(root).resolve()
    if root.name=='Source' and root.parent.name=='ios' and root.parents[1].name.startswith('Build-') and root.parents[2].name=='AVS-Next-Releases' and (root.parents[3]/'UniversalManager').is_dir():
        return root.parents[3]/'UniversalManager/Toolchains/Next/iOSTorch503'
    return root.parent/'RuntimeCache/iOSTorch503'

def stage_closure(stage,plan,cache,assets,*,acquire=native.acquire,symbol_check=native.module_symbol,edit=relocation.rewrite,local_wheel=None):
    # Existing stage remains unchanged on download, metadata, Mach-O, or layout failure.
    with helpers(assets) as c:
        if plan['target']!=target() or plan['closure_id']!=c.stable493([plan['target'],plan['wheels'],plan['metadata']]):raise ValueError('iOS torch closure identity mismatch')
        lock=dict(schema=1,commit='0'*40,closure_id=plan['closure_id'],target=plan['target'],wheels=plan['wheels'])
        local=source505.inspect_wheel(local_wheel,assets)[0] if local_wheel is not None else None
        rows=native.validate_lock(lock,assets,allow_pure=True,local_torch=local)
        if local is not None and local not in rows:raise ValueError('local torch differs from plan')
        if set(plan['metadata'])!={w['name'] for w in rows}:raise ValueError('iOS torch metadata inventory mismatch')
        if not any(w['name']=='torch' and any(c.compatible494(t,plan['target']) for t in c.parse_wheel_filename(w['filename'])[3]) for w in rows):raise ValueError('native torch missing from closure')
        with tempfile.TemporaryDirectory(prefix='.ios-torch503-',dir=stage.parent) as tmp:
            work=Path(tmp);candidate=work/'candidate';shutil.copytree(stage,candidate)
            items=[];total=0;native_images=[]
            for w in rows:
                tags=c.parse_wheel_filename(w['filename'])[3];pure=not any(c.compatible494(t,plan['target']) for t in tags)
                # Hash-addressed directory avoids same-name collisions across releases.
                folder=cache/w['sha256'];folder.mkdir(parents=True,exist_ok=True)
                if folder.is_symlink():raise ValueError('linked wheel cache')
                p=local_wheel if w==local else acquire(w,folder)
                item=native.stage_wheel(candidate,w,p,assets,symbol_check,pure=pure,expected_metadata=plan['metadata'][w['name']],native_images=native_images);items.append(item);total+=item['expanded_bytes']
                if total>native.MAX_TOTAL:raise ValueError('iOS torch aggregate expansion limit')
            if not any(x['name']=='torch' and 'torch._C' in x['extensions'] for x in items):raise ValueError('torch Python _C binding missing')
            relocated=relocation.relocate(candidate,native_images,edit)
            # Check every dependency of every Mach-O before publishing candidate.
            images=native.ditto.verify_bundle(candidate)['native_images']
            for info in images.values():
                for dep in info['dependencies']:
                    if not dep.startswith(('/usr/lib/','/System/Library/Frameworks/','@rpath/')) or (dep.startswith('@rpath/') and 'Frameworks/'+dep[7:] not in images):raise ValueError('unresolved iOS torch native dependency: '+dep)
            std=candidate/'python/lib'/('python'+'.'.join(legacy.VERSION.split('.')[:2]))
            if not (std/'torch/__init__.py').is_file():raise ValueError('torch Python package missing')
            if any((std/name).exists() for name in ('avs_dependencies_e11c.py','avs_graph_e11c4c.py','avs_japanese_frontend343.py','_avs_packaging_e11c','_avs_ios_torch_load505.py','_avs_ios_torch_load505.json','_avs_ios_torch_probe506.json')):raise ValueError('iOS torch shadows AVS shared modules')
            mappings={x['original']:x['framework'] for x in relocated if x['support']}
            if mappings:
                (std/'_avs_ios_torch_load505.json').write_text(json.dumps(mappings,sort_keys=True),encoding='utf8')
            torch_row=next(w for w in rows if w['name']=='torch')
            (std/'_avs_ios_torch_probe506.json').write_text(json.dumps(dict(schema=1,closure_id=plan['closure_id'],version=torch_row['version']),sort_keys=True),encoding='utf8')
            backup=work/'old';stage.rename(backup)
            try:candidate.rename(stage)
            except BaseException:backup.rename(stage);raise
            return dict(closure_id=plan['closure_id'],wheels=items,relocated_frameworks=relocated,signed=False,runtime_ready=False)

def prepare(ctx,stage):
    mode=os.environ.get(MODE,'auto').lower()
    if mode not in ('auto','0','1'):raise ValueError('invalid '+MODE)
    result=dict(target='ios',packaged=False,runtimeVerified=False,signed=False)
    if mode=='0':return dict(result,reason='disabled')
    if os.environ.get('AVS_NEXT_IOS_NATIVE_LOCK496'):
        if mode=='1':raise ValueError('explicit native lock takes precedence; automatic torch cannot be required simultaneously')
        return dict(result,reason='explicit native lock takes precedence')
    assets=ctx.source/'Flutter/assets/embedded_python'
    try:
        commit,wheel,digest=source505.approved();cache=cache_root(ctx.source)
        if wheel is not None:
            local=source505.inspect_wheel(wheel,assets,digest)
            report=stage_closure(stage,resolve(assets,local=local),cache,assets,local_wheel=wheel)
            report['source_build']=dict(origin='explicit-local-wheel',sha256=digest,device_tested=False)
        else:
            try:plan=resolve(assets)
            except Unavailable:
                if not commit:raise
                cache.mkdir(parents=True,exist_ok=True)
                with tempfile.TemporaryDirectory(prefix='.ios-source505-',dir=cache) as tmp:
                    wheel,provenance=source505.build(commit,Path(tmp))
                    local=source505.inspect_wheel(wheel,assets)
                    report=stage_closure(stage,resolve(assets,local=local),cache,assets,local_wheel=wheel)
                    report['source_build']={**provenance,'sha256':local[0]['sha256']}
            else:report=stage_closure(stage,plan,cache,assets)
    except (OSError,ValueError,KeyError,TypeError,RuntimeError,subprocess.SubprocessError) as exc:
        if mode=='1':raise RuntimeError('iOS torch required but unavailable: '+str(exc)) from exc
        print('[WARN] iOS Python torch not bundled: '+str(exc),flush=True)
        return dict(result,reason=str(exc))
    return dict(result,packaged=True,**{k:v for k,v in report.items() if k!='signed'})
