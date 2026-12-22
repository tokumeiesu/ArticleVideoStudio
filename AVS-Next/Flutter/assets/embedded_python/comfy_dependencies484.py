"""Release-specific official dependency acquisition (desktop private CPython).
Metadata-only planning, verified wheels, immutable per-plan cache; no imports
of downloaded packages or system pip. No execution approval is granted here.
"""
import hashlib,json,re,tempfile,shutil,sys
from pathlib import Path
from importlib.metadata import distributions
from _avs_packaging_e11c.requirements import Requirement
from _avs_packaging_e11c.utils import canonicalize_name
from comfy_source480 import read_json,HEX
from comfy_backend483 import approved_assets,dependency_report
import native_torch as nt
import torch_extensions475 as ext
import dependency_setup as ds


def stable(value):
    return hashlib.sha256(json.dumps(value,sort_keys=True,separators=(',',':'),ensure_ascii=True).encode()).hexdigest()


def manager_requirements489(candidate):
    """Only the exact verified upstream release determines Manager requirements."""
    tree=candidate/'prepared480/tree'; path=tree/'manager_requirements.txt'
    if path.is_symlink() or not path.is_file() or path.stat().st_size>128*1024:
        raise ValueError('official Manager requirements unavailable in this release')
    rows=[re.split(r'\s+#',line.strip(),maxsplit=1)[0].strip() for line in path.read_text(encoding='utf-8-sig').splitlines() if line.strip() and not line.lstrip().startswith('#')]
    parsed=[Requirement(r) for r in rows]
    if any(r.url for r in parsed) or not any(canonicalize_name(r.name)=='comfyui-manager' for r in parsed):
        raise ValueError('unsupported official Manager requirement declaration')
    return rows


def manager_mode489(req):
    flag=req.get('manager489',False)
    if type(flag) is not bool:raise ValueError('invalid Manager mode')
    return flag


def context(root,base,req):
    # The approval here is for hash identity validation ONLY. No source executed.
    candidate,source,front=approved_assets(root,dict(req,approved=True))
    descriptor=nt.record(nt.torch_path527(base))
    fixed={p['name']:p['version'] for p in descriptor['packages']}
    site=nt.torch_path527(base)/'installed/site'
    roots=[re.split(r'\s+#',r,maxsplit=1)[0].strip() for r in source['requirements']]
    if manager_mode489(req):roots.extend(manager_requirements489(candidate))
    # Existing fixed bundle dependencies participate in the solve, not just version pins.
    for d in distributions(path=[str(site)]):
        if canonicalize_name(d.metadata['Name']) in fixed:roots.extend(d.requires or [])
    roots=list(dict.fromkeys(roots))
    # Extras of fixed packages cannot be added without replacing the verified bundle.
    for r in roots:
        if not r:raise ValueError('empty official requirement')
        Requirement(r)
    identity=dict(schema=1,commit=req['commit'],source_sha256=req['source_sha256'],wheel_sha256=front['wheel_sha256'],frontend_version=front['version'],torch_sha256=stable(descriptor),requirements_sha256=stable(roots),abi=ext.abi())
    if manager_mode489(req):identity['manager489']=True
    return candidate,site,fixed,roots,identity


def cache_dir(candidate,manager=False):
    p=candidate/(('manager-dependencies489' if manager else 'dependencies484')+('-cu128-527' if nt.PROFILE527=='cu128' else ''))
    if p.is_symlink() or p.exists() and not p.is_dir():raise ValueError('invalid dependency store')
    p.mkdir(exist_ok=True)
    return p


def checked_lock(plan,identity,fixed):
    if not isinstance(plan,dict) or set(plan)!={'identity','wheels','extras'} or plan['identity']!=identity:raise ValueError('dependency candidate identity changed')
    lock=plan['wheels']
    if not isinstance(lock,dict) or set(lock)!={'schema','abi','packages'} or lock['schema']!=1 or lock['abi']!=ext.abi():raise ValueError('invalid dependency lock')
    es=ext.entries(lock) if lock['packages'] else {}
    if set(es)&set(fixed):raise ValueError('dependency replaces fixed PyTorch')
    extras=ext.extras_map477(plan['extras'],set(es)) if plan['extras'] else None
    front=es.get('comfyui-frontend-package')
    if not front or front['version']!=identity['frontend_version'] or front['sha256']!=identity['wheel_sha256']:raise ValueError('frontend dependency wheel differs from verified GUI')
    return es,extras


def reserved(candidate):
    return {n.removesuffix('.py') for ns in nt.ROOTS.values() for n in ns}|{p.name.split('.')[0] for p in (candidate/'prepared480/tree').iterdir()}|{'comfy_dependencies484','comfy_backend483','comfy_source480','comfy_frontend481','comfy_models478','comfy_registry485'}


def verify_into(plan,identity,fixed,roots,candidate,site,cache,scratch):
    es,extras=checked_lock(plan,identity,fixed)
    dest=scratch/'official-dependencies';dest.mkdir()
    if es:ext.inspect(plan['wheels'],cache,fixed,reserved(candidate),dest,extras477=extras)
    # Verify the actual distribution metadata, including original roots, not merely
    # the index's claimed dependencies or the internally consistent lock.
    issues=dependency_report(roots,[site,dest],identity['frontend_version'])
    if issues:raise ValueError('official dependencies not satisfied: '+'; '.join(issues))
    if identity.get('manager489') is True and not (dest/'comfyui_manager/__init__.py').is_file():raise ValueError('official Manager module missing')
    return [site,dest]


def read_ready(store,identity,fixed):
    pointer=store/'ready.json'
    if not pointer.exists() and not pointer.is_symlink():return None
    row=read_json(pointer,128*1024)
    if not isinstance(row,dict) or set(row)!={'id','plan'} or not HEX.fullmatch(str(row['id'])) or stable(row['plan'])!=row['id']:raise ValueError('invalid official dependency receipt')
    # A different verified torch bundle means the old plan is no longer current.
    if row['plan']['identity']!=identity:return None
    checked_lock(row['plan'],identity,fixed)
    return row


def status(root,base,req):
    candidate,site,fixed,roots,identity=context(root,base,req)
    store=cache_dir(candidate,manager_mode489(req));row=read_ready(store,identity,fixed)
    if row is None:return dict(commit=identity['commit'],dependency_id=None,executed=False,runtime_ready=False)
    es,_=checked_lock(row['plan'],identity,fixed);cache=store/row['id']
    if cache.is_symlink() or not cache.is_dir():raise ValueError('missing official dependency cache')
    for item in es.values():
        p=cache/(item['sha256']+'.whl')
        if p.is_symlink() or not p.is_file() or p.stat().st_size!=item['size'] or ext.digest(p)!=item['sha256']:raise ValueError('missing or altered official dependency: '+item['name'])
    return dict(commit=identity['commit'],dependency_id=row['id'],packages=len(es),executed=False,runtime_ready=False)


def stage(root,base,req):
    candidate,site,fixed,roots,identity=context(root,base,req)
    store=cache_dir(candidate,manager_mode489(req))
    if not req.get('force'):
        try:
            previous=status(root,base,req)
            if previous['dependency_id']:return dict(previous,reused=True)
        except (ValueError,OSError):pass # repair by acquiring a verified candidate
    resolved=ext.auto_plan476(roots,[],ds.release,fixed,all_wheels484=True)
    plan=dict(identity=identity,**resolved)
    es,_=checked_lock(plan,identity,fixed);pid=stable(plan)
    cache=store/pid
    if cache.is_symlink() or cache.exists() and not cache.is_dir():raise ValueError('invalid official wheel cache')
    cache.mkdir(exist_ok=True)
    for item in es.values():ext.acquire(item,cache)
    with tempfile.TemporaryDirectory(prefix='avs-official-dependency-check-') as tmp:
        verify_into(plan,identity,fixed,roots,candidate,site,cache,Path(tmp))
    # Publish only after every wheel was verified and actual root closure passes.
    # Old receipt and wheel directories survive any failed update attempt.
    ds.atomic_write(store/'ready.json',json.dumps(dict(id=pid,plan=plan),sort_keys=True).encode())
    return dict(commit=identity['commit'],dependency_id=pid,packages=len(es),executed=False,runtime_ready=False,reused=False)


def launch_sites(root,base,req,scratch):
    candidate,site,fixed,roots,identity=context(root,base,req)
    store=cache_dir(candidate,manager_mode489(req));row=read_ready(store,identity,fixed)
    if row is None or row['id']!=req['dependency_id']:raise ValueError('approved official dependency candidate changed')
    cache=store/row['id']
    if cache.is_symlink() or not cache.is_dir():raise ValueError('missing official dependency cache')
    return verify_into(row['plan'],identity,fixed,roots,candidate,site,cache,scratch)
