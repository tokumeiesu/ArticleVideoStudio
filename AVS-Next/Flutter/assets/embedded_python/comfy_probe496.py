"""Explicit Android native import diagnostics; never called by auto updater.
Run only in the disposable app-owned probe process, not the editor interpreter.
The same-UID process is crash containment, NOT a security sandbox.
"""
if 'status495' not in globals():
    from comfy_native495 import context495,status495,stable493,read_json,inventory,HEX,dispatch as dispatch495
else:
    dispatch495=dispatch
import importlib,importlib.machinery,importlib.util,json,os,re,sys
from pathlib import Path


def modules496(row):
    files=row['files'];roots=set()
    for audit in row['audits'].values():
        for path in audit['binaries']:
            first=path.split('/')[0]
            if re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]*',first) and first+'/__init__.py' in files:
                roots.add(first)
            elif '/' not in path:
                for suffix in importlib.machinery.EXTENSION_SUFFIXES:
                    if path.endswith(suffix) and re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]*',name:=path[:-len(suffix)]):
                        roots.add(name);break
    if len(roots)>128:raise ValueError('too many native import roots for diagnostic')
    return sorted(roots)


def snapshot496(req):
    ctx,_,_,store,pure=context495(req);r=status495(req)
    if not r.get('id'):raise ValueError('verified dependency closure required')
    dest=store/r['id'];row=read_json(dest/'receipt.json',32*1024**2)
    if row['id']!=r['id'] or row['plan']['context']!=ctx or inventory(dest/'site')!=row['files']:raise ValueError('closure changed')
    # Bind approval to both actual trees (not just the plan ID).
    identity=dict(id=r['id'],commit=r['commit'],target=ctx['target'],receipt_sha256=stable493(row),pure_files_sha256=stable493(inventory(pure)),modules=modules496(row),blockers=r['blockers'])
    return identity,pure,dest/'site',r


def plan496(req):
    identity,_,_,r=snapshot496(req)
    if identity['target']['os']=='ios':
        # Export includes only the exact wheel descriptors selected by 495.
        lock=dict(schema=1,commit=identity['commit'],closure_id=identity['id'],target=identity['target'],blockers=r['blockers'],wheels=r['signed_build_inputs'])
        return dict(approval=identity,ios_lock=lock,executed=False,runtime_ready=False)
    return dict(approval=identity,executed=False,runtime_ready=False)


def tensor497(torch,inside,*,core_check=None):
    """Tiny numerical smoke tests, never a performance or model-compatibility claim."""
    from contextlib import nullcontext
    import math,time
    report=dict(version=str(getattr(torch,'__version__','unknown'))[:100],native_core=False,devices=[],cpu_ok=False)
    core=getattr(torch,'_C',None)
    origin=getattr(core,'__file__',None)
    # Do not accept an arbitrary Python substitute or an unapproved native core.
    if not (core_check(core) if core_check is not None else isinstance(origin,str) and origin.endswith(tuple(importlib.machinery.EXTENSION_SUFFIXES)) and inside(origin)):
        report['error']='PyTorch native core not in approved candidate';return report
    report['native_core']=True
    version=getattr(torch,'version',None)
    report['cuda_build']=str(getattr(version,'cuda',None))[:100]
    report['hip_build']=str(getattr(version,'hip',None))[:100]
    def attempt(device,available):
        row=dict(device=device,available=None,operations=[],state='unavailable')
        try:
            row['available']=bool(available()) if available is not None else None
            if row['available'] is not True:
                if row['available'] is None:row['state']='api-unavailable'
                return row
            row['state']='failed'
            start=time.monotonic()
            guard=getattr(torch,'inference_mode',None)
            with (guard() if callable(guard) else nullcontext()):
                def check(name,value,expected,shape):
                    # Check actual tensor device before copy back (not proof of kernel dispatch).
                    if tuple(value.shape)!=shape:raise ValueError(name+' shape mismatch')
                    actual=str(value.device.type)
                    if actual!=device:raise ValueError('unexpected tensor device '+actual)
                    values=value.detach().to('cpu').reshape(-1).tolist()
                    if len(values)!=len(expected) or any(not math.isfinite(float(a)) or abs(float(a)-b)>1e-4 for a,b in zip(values,expected)):
                        raise ValueError(name+' numerical mismatch')
                    row['operations'].append(name)
                def transfer(t):
                    move=getattr(t,'vulkan',None) if device=='vulkan' else None
                    return move() if callable(move) else t.to(device)
                a=transfer(torch.tensor([[1.,2.],[3.,4.]],dtype=torch.float32))
                b=transfer(torch.tensor([[2.,0.],[1.,2.]],dtype=torch.float32))
                check('add',a+b,[3.,2.,4.,6.],(2,2))
                check('matmul',torch.matmul(a,b),[4.,4.,10.,8.],(2,2))
                image=transfer(torch.tensor([[[[1.,2.,3.],[4.,5.,6.],[7.,8.,9.]]]],dtype=torch.float32))
                kernel=transfer(torch.tensor([[[[1.,0.],[0.,1.]]]],dtype=torch.float32))
                check('conv2d',torch.nn.functional.conv2d(image,kernel),[6.,8.,12.,14.],(1,1,2,2))
            row['state']='passed';row['elapsed_ms']=round((time.monotonic()-start)*1000,3)
        except Exception as e:
            row['state']='failed';row['error']=(type(e).__name__+': '+str(e))[:600]
        return row
    def api(*parts):
        obj=torch
        for part in parts:obj=getattr(obj,part,None)
        return obj if callable(obj) else None
    for device,available in [('cpu',lambda:True),('cuda',api('cuda','is_available')),('mps',api('backends','mps','is_available')),('vulkan',api('is_vulkan_available') or api('backends','vulkan','is_available') or api('_C','_is_vulkan_available'))]:
        report['devices'].append(attempt(device,available))
    report['cpu_ok']=report['devices'][0]['state']=='passed'
    return report


def imports496(modules,sites,*,check_tensor=False):
    # The isolated Python home is first. No .pth files, site.addsitedir, cwd or upstream code.
    old=list(sys.path);roots=[p.resolve(strict=True) for p in sites]
    if any(str(p) in old for p in roots):raise ValueError('candidate already on import path')
    before=set(sys.modules);results=[]
    def inside(p):
        try:return any(Path(p).resolve(strict=True).is_relative_to(r) for r in roots)
        except (OSError,TypeError,ValueError):return False
    sys.path.extend(map(str,roots));importlib.invalidate_caches()
    try:
        for name in modules:
            try:
                if name in before:raise ValueError('module already imported before probe')
                spec=importlib.util.find_spec(name)
                if spec is None or not inside(spec.origin):raise ValueError('module not in approved candidate')
                mod=importlib.import_module(name)
                if not inside(getattr(mod,'__file__',None)):raise ValueError('module origin not in approved candidate')
                results.append(dict(module=name,import_ok=True))
            except Exception as e:results.append(dict(module=name,import_ok=False,error=(type(e).__name__+': '+str(e))[:600]))
        loaded=[]
        for name,m in list(sys.modules.items()):
            origin=getattr(m,'__file__',None)
            if name not in before and isinstance(origin,str) and origin.endswith(tuple(importlib.machinery.EXTENSION_SUFFIXES)) and inside(origin):
                loaded.append(name)
        result=dict(imports=results,native_extensions=sorted(loaded)[:256],native_count=len(loaded),all_imports_ok=bool(results) and all(x['import_ok'] for x in results))
        if check_tensor:
            if any(x['module']=='torch' and x['import_ok'] for x in results):result['tensor497']=tensor497(sys.modules['torch'],inside)
            else:result['tensor497']=dict(native_core=False,cpu_ok=False,devices=[],error='Approved torch import unavailable')
        return result
    finally:
        sys.path[:]=old;importlib.invalidate_caches()


def probe496(req,*,check_tensor=False):
    if sys.platform!='android':raise ValueError('native probe only on Android')
    if req.get('disposable_process') is not True:raise ValueError('dedicated probe process required')
    identity,pure,site,_=snapshot496(req)
    if identity['target']['os']!='android' or req.get('approval')!=identity or not identity['modules']:raise ValueError('native probe approval missing or changed')
    # No automatic import; caller confirms exact candidate and starts separate process.
    result=imports496(identity['modules'],[pure,site],check_tensor=check_tensor)
    return dict(id=identity['id'],commit=identity['commit'],**result,blockers=identity['blockers'],executed=True,runtime_ready=False,official_backend=False)



def bundled_torch498(req):
    if sys.platform!='android' or req.get('disposable_process') is not True:
        raise ValueError('Android dedicated probe process required')
    root=Path(sys.prefix)/'lib/python3.14/avs_torch498'
    if not root.exists():raise ValueError('APK does not contain a build-time Python torch wheelhouse')
    if root.is_symlink():raise ValueError('invalid bundled torch path')
    row=read_json(root/'receipt.json',32*1024**2)
    site=root/'site'
    if row.get('schema')!=1 or row.get('target',{}).get('abi')!='cp314' or row.get('target',{}).get('os')!='android' or not HEX.fullmatch(row.get('id','')) or row.get('runtime_ready') is not False or inventory(site)!=row.get('files'):
        raise ValueError('bundled torch integrity mismatch')
    # Keep the optional site out of the editor interpreter's search path.
    result=imports496(['torch'],[site],check_tensor=True)
    return dict(id=row['id'],**result,executed=True,runtime_ready=False,official_backend=False,source='apk-wheelhouse498')


def dispatch(raw):
    try:
        req=json.loads(raw);op=req['op']
        if op=='mobile_probe_plan496':result=plan496(req)
        elif op=='mobile_probe_run496':result=probe496(req)
        elif op=='mobile_probe_run497':result=probe496(req,check_tensor=True)
        elif op=='mobile_bundled_torch498':result=bundled_torch498(req)
        else:return dispatch495(raw)
        return json.dumps(dict(ok=True,recipe=result),ensure_ascii=False)
    except Exception as e:return json.dumps(dict(ok=False,error=str(e)[:1000]),ensure_ascii=False)
