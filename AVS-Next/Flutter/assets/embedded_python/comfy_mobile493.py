"""Mobile upstream dependency staging. Never add downloaded code to sys.path.
App-owned transport supplies PyPI metadata and hash-locked wheel files.
Native wheels remain explicit blockers, not substitutes for app-bundled libraries.
"""
if 'mobile_preflight492' not in globals():
    from comfy_mobile492 import mobile_preflight492, bundled_sites492, dispatch as dispatch492
    from comfy_source480 import prepare, read_json, digest, plain, parts, inventory, HEX, manager_read519
    from comfy_frontend481 import serve_manifest482, dependency_report, FRONT
else:
    dispatch492=dispatch
import hashlib, json, os, re, shutil, stat, sys, tempfile, unicodedata, zipfile
from pathlib import Path
from email.parser import BytesParser
from importlib.metadata import distributions
from urllib.parse import urlsplit, unquote
from _avs_packaging_e11c.requirements import Requirement
from _avs_packaging_e11c.markers import default_environment
from _avs_packaging_e11c.utils import canonicalize_name, parse_wheel_filename
from _avs_packaging_e11c.version import Version
from _avs_packaging_e11c.specifiers import SpecifierSet
from _avs_packaging_e11c.tags import parse_tag

WHEEL493=512*1024**2
TOTAL493=2*1024**3

def stable493(value):
    return hashlib.sha256(json.dumps(value,sort_keys=True,separators=(',',':'),ensure_ascii=True).encode()).hexdigest()

def clean493(raw):return re.split(r'\s+#',raw,maxsplit=1)[0].strip()

def meta493(info):
    deps=info.get('requires_dist') or [];extras=info.get('provides_extra') or [];py=info.get('requires_python') or ''
    if not isinstance(deps,list) or len(deps)>256 or not isinstance(extras,list) or len(extras)>128 or len(py)>256:raise ValueError('dependency metadata limit')
    return dict(requires_dist=sorted(set(str(Requirement(x)) for x in deps)),provides_extra=sorted(set(canonicalize_name(x) for x in extras)),requires_python=str(SpecifierSet(py)))

def wheel493(f,n,v,env):
    try:
        if f.get('packagetype')!='bdist_wheel' or f.get('yanked') is not False:return None
        filename=f['filename'];name,version,_,tags=parse_wheel_filename(filename)
        if name!=n or str(version)!=v or not any(t.abi=='none' and t.platform=='any' and t.interpreter in ('py3','py'+env['python_version'].replace('.','')) for t in tags):return None
        if not re.fullmatch(r'[A-Za-z0-9_.+!-]{1,200}\.whl',filename) or not SpecifierSet(f.get('requires_python') or '').contains(env['python_full_version'],prereleases=True):return None
        size=f['size'];sha=f['digests']['sha256'];url=f['url'];u=urlsplit(url)
        if type(size) is not int or not 0<size<=WHEEL493 or not HEX.fullmatch(sha) or u.scheme!='https' or u.netloc!='files.pythonhosted.org' or not u.path.startswith('/packages/') or unquote(u.path.rsplit('/',1)[-1])!=filename or u.query or u.fragment:return None
        return dict(name=n,version=v,filename=filename,size=size,sha256=sha,url=url)
    except (ValueError,TypeError,KeyError,AttributeError):return None

def metadata493(req):
    name=req['name'];version=req.get('version');raw=json.loads(req['raw']);env=default_environment()
    if not re.fullmatch(r'[a-z0-9][a-z0-9-]{0,79}',name) or canonicalize_name(raw['info']['name'])!=name:raise ValueError('PyPI identity mismatch')
    if version is None:
        rows=raw['releases'];versions=[]
        if len(rows)>4096:raise ValueError('release catalog limit')
        for v,files in rows.items():
            try:
                if str(Version(v))==v and re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9.!+_-]{0,63}',v) and any(wheel493(f,name,v,env) for f in files):versions.append(v)
            except ValueError:continue
        return dict(versions=sorted(versions,key=Version,reverse=True))
    if str(Version(raw['info']['version']))!=version:raise ValueError('PyPI release identity mismatch')
    choices=[x for f in raw['urls'] if (x:=wheel493(f,name,version,env))]
    info=meta493(raw['info'])
    if not SpecifierSet(info['requires_python']).contains(env['python_full_version'],prereleases=True):choices=[]
    return dict(release=dict(wheel=min(choices,key=lambda x:x['filename']) if choices else None,**info))

class Need493(Exception):
    def __init__(self,name,version=None):self.name=name;self.version=version

def solve493(roots,fixed,frontend,catalog,releases,env,*,strict_fixed=False,require_complete=False):
    """Resolve pure subset; missing platform wheels are explicit unsatisfied roots.
    Bounded backtracking handles shared constraints and extras. No fake distributions.
    """
    visits=0
    def closure(selected):
        constraints={};extras={};issues=set();pending=[(r,'') for r in roots];seen=set()
        while pending:
            raw,extra=pending.pop()
            if (raw,extra) in seen:continue
            seen.add((raw,extra))
            if len(seen)>10000:raise ValueError('dependency closure limit')
            try:r=Requirement(clean493(raw))
            except ValueError:issues.add('unsupported: '+raw);continue
            if r.marker and not r.marker.evaluate(environment=dict(env,extra=extra)):continue
            n=canonicalize_name(r.name)
            if r.url:issues.add('unsupported URL: '+raw);continue
            constraints.setdefault(n,set()).add(str(r.specifier));xs=extras.setdefault(n,set());xs.update(canonicalize_name(x) for x in r.extras)
            item=fixed.get(n) or selected.get(n)
            if item:
                for dep in item['requires_dist']:
                    pending.extend((dep,e) for e in ('',*sorted(xs)))
        return constraints,extras,issues
    def search(selected,blocked):
        nonlocal visits
        visits+=1
        if visits>1024:raise ValueError('dependency search limit')
        cs,xs,issues=closure(selected)
        if len(cs)>128:raise ValueError('dependency count limit')
        for n,specs in cs.items():
            version=frontend if n==FRONT else fixed[n]['version'] if n in fixed else selected[n]['wheel']['version'] if n in selected else None
            if version is not None:
                item=fixed.get(n) or selected.get(n)
                valid=all(SpecifierSet(s).contains(version,prereleases=True) for s in specs) and xs[n]<=set(item['provides_extra'] if item else [])
                if item:valid=valid and SpecifierSet(item['requires_python']).contains(env['python_full_version'],prereleases=True)
                if not valid:
                    if n in selected or strict_fixed:return None
                    issues.add('bundled/static dependency mismatch: '+n+' '+','.join(sorted(specs)))
        pending=sorted(set(cs)-set(fixed)-set(selected)-set(blocked)-{FRONT})
        if not pending:
            if require_complete and (issues or any(n in cs for n in blocked)):return None
            # A prior platform blocker may have gained additional constraints.
            issues.update('no compatible pure wheel (native/build required or unavailable): '+n+' '+','.join(sorted(cs[n])) for n in blocked if n in cs)
            return dict(wheels=[selected[n]['wheel'] for n in sorted(selected)],metadata={n:{k:v for k,v in selected[n].items() if k!='wheel'} for n in sorted(selected)},issues=sorted(issues),extras={n:sorted(v) for n,v in sorted(xs.items()) if v})
        n=pending[0]
        if n not in catalog:raise Need493(n)
        specs=[SpecifierSet(s) for s in cs[n]]
        versions=[v for v in catalog[n] if all(s.contains(v,prereleases=any(x.prereleases for x in specs)) for s in specs)]
        if not versions:
            if require_complete or catalog[n]:return None # version conflict, not a missing platform wheel
            return search(selected,blocked|{n})
        for v in versions[:24]:
            key=n+'=='+v
            if key not in releases:raise Need493(n,v)
            item=releases[key]
            if item['wheel'] is None:continue
            found=search({**selected,n:item},blocked)
            if found is not None:return found
        # Do not hide an incompatible closure by declaring the parent optional.
        if len(versions)>24:raise ValueError('compatible version search limit: '+n)
        if require_complete or any(releases[n+'=='+v]['wheel'] is not None for v in versions):return None
        return search(selected,blocked|{n})
    found=search({},set())
    if found is None:raise ValueError('pure dependency version/extra conflict')
    if sum(w['size'] for w in found['wheels'])>TOTAL493:raise ValueError('dependency storage limit')
    return found

def registry_module513():
    # Same trusted Registry implementation as the acquisition path. Mobile
    # concatenates the source; standalone tests use the module.
    if '_avs_registry513' in globals():return _avs_registry513
    import comfy_registry485
    return comfy_registry485

def registry_candidates513(base):
    m=registry_module513()
    return m.selected517(base)

def apk_site513():
    if sys.platform!='android':return None
    bundle=Path(sys.prefix)/'lib/python3.14/avs_torch498'
    if not bundle.exists() and not bundle.is_symlink():return None
    if bundle.is_symlink():raise ValueError('linked APK torch bundle')
    row=read_json(bundle/'receipt.json',32*1024**2);site=bundle/'site'
    if row.get('schema')!=1 or row.get('target',{}).get('abi')!='cp314' or row.get('target',{}).get('os')!='android' or row.get('runtime_ready') is not False or not HEX.fullmatch(row.get('id','')) or inventory(site)!=row.get('files'):
        raise ValueError('APK torch integrity mismatch')
    return site

def manager_mode515(req):
    flag=req.get('manager515',False)
    combined=req.get('manager_registry524',False)
    if type(flag) is not bool or type(combined) is not bool or combined!=(flag and req.get('registry513') is True):raise ValueError('invalid or combined Manager mode')
    return flag

def manager_roots515(candidate):
    path=candidate/'prepared480/tree/manager_requirements.txt'
    if not plain(path) or path.stat().st_size>128*1024:raise ValueError('official Manager requirements unavailable')
    rows=[clean493(x) for x in path.read_text(encoding='utf-8-sig').splitlines() if x.strip() and not x.lstrip().startswith('#')]
    parsed=[Requirement(x) for x in rows]
    if any(x.url for x in parsed) or not any(canonicalize_name(x.name)=='comfyui-manager' for x in parsed):raise ValueError('unsupported official Manager requirements')
    return rows

def sites513(req):
    sites=bundled_sites492()
    if req.get('registry513') is True or manager_mode515(req):
        apk=apk_site513()
        if apk is not None and apk not in sites:sites.append(apk)
    return sites

def context493(req):
    root=Path(req['root']);commit=req['commit'];source=prepare(root,commit);front=serve_manifest482(root,commit)
    receipt=read_json(root/commit/'receipt.json',8192)
    if receipt['sha256']!=req['source_sha256'] or front['wheel_sha256']!=req['wheel_sha256']:raise ValueError('mobile candidate identity changed')
    fixed={}
    for d in distributions(path=[str(p) for p in sites513(req)]):
        n=canonicalize_name(d.metadata['Name'])
        if n in fixed:raise ValueError('duplicate bundled distribution: '+n)
        fixed[n]=dict(version=d.version,**meta493(dict(requires_dist=d.requires,provides_extra=d.metadata.get_all('Provides-Extra',[]),requires_python=d.metadata.get('Requires-Python'))))
    env=default_environment()
    identity=dict(commit=commit,source_sha256=receipt['sha256'],wheel_sha256=front['wheel_sha256'],frontend_version=front['version'],environment=env,fixed_sha256=stable493(fixed),requirements_sha256=stable493(source['requirements']))
    roots=list(source['requirements'])
    combined=req.get('registry513') is True
    manager=manager_mode515(req)
    if manager:
        roots.extend(manager_roots515(root/commit));roots.extend(manager_read519(root/commit/"manager-approved519.json"));roots=list(dict.fromkeys(roots))
        identity.update(manager515=True,requirements_sha256=stable493(roots))
    if combined:
        nodes=registry_candidates513(root.parent)
        if not nodes:raise ValueError('no Registry candidates')
        for n in nodes:
            for raw in n['requirements']:
                r=Requirement(raw)
                if r.url:raise ValueError('unsupported node requirement URL: '+raw)
                if raw not in roots:roots.append(raw)
        identity.update(registry_sha513=stable493(nodes),requirements_sha256=stable493(roots))
        if req.get('registry_sha513') not in (None,identity['registry_sha513']):raise ValueError('approved Registry candidates changed')
    store=root/commit/('mobile-manager-registry-dependencies524' if manager and combined else 'mobile-manager-dependencies515' if manager else 'mobile-registry-dependencies513' if combined else 'mobile-dependencies493')
    if store.is_symlink() or store.exists() and not store.is_dir():raise ValueError('invalid mobile dependency store')
    store.mkdir(exist_ok=True)
    return identity,roots,fixed,store

def context_snapshot493(req):
    identity,roots,fixed,_=context493(req)
    return dict(identity=identity,roots=roots,fixed=fixed)

def plan493(req,*,trusted=False):
    snap=context_snapshot493(req) if trusted or 'snapshot' not in req else req['snapshot']
    identity,roots,fixed=snap['identity'],snap['roots'],snap['fixed']
    if identity['commit']!=req['commit'] or identity['source_sha256']!=req['source_sha256'] or identity['wheel_sha256']!=req['wheel_sha256'] or identity['fixed_sha256']!=stable493(fixed) or identity['requirements_sha256']!=stable493(roots):raise ValueError('mobile dependency snapshot mismatch')
    try:result=solve493(roots,fixed,identity['frontend_version'],req.get('catalog',{}),req.get('releases',{}),identity['environment'],strict_fixed=req.get('registry513') is True)
    except Need493 as e:return dict(state='metadata',name=e.name,version=e.version)
    plan=dict(identity=identity,**result)
    return dict(state='draft',plan=plan,id=stable493(plan))

def stage493(req):
    identity,roots,fixed,store=context493(req);plan=req['plan'];pid=stable493(plan)
    if plan['identity']!=identity or req['id']!=pid:raise ValueError('mobile dependency candidate changed')
    # Recompute against the same metadata; caller cannot select arbitrary extra wheels.
    again=plan493(req,trusted=True)
    if again.get('plan')!=plan:raise ValueError('mobile dependency plan changed')
    stage_name=req['stage']
    if not re.fullmatch(r'\.mobile-download-[A-Za-z0-9_-]{1,64}',stage_name):raise ValueError('invalid stage')
    download=store.parent/stage_name
    if download.is_symlink() or not download.is_dir():raise ValueError('invalid stage directory')
    dest=store/pid;temp=Path(tempfile.mkdtemp(prefix='.verify-',dir=store));site=temp/'site';site.mkdir()
    try:
        owners={};total=0
        reserved={p.name.split('.')[0].casefold() for p in (store.parent/'prepared480/tree').iterdir()}|{n.casefold() for n in sys.stdlib_module_names}|{'_avs_packaging_e11c'}
        for p in sites513(req):reserved.update(x.name.split('.')[0].casefold() for x in p.iterdir())
        for w in plan['wheels']:
            f=download/w['filename']
            if not plain(f) or f.stat().st_size!=w['size'] or digest(f)!=w['sha256']:raise ValueError('wheel hash/size mismatch: '+w['name'])
            with zipfile.ZipFile(f) as z:
                infos=z.infolist();seen=set();metadata=[];wheelmeta=[];paths={}
                if not infos or len(infos)>30000:raise ValueError('wheel entry count')
                for i in infos:
                    n=i.orig_filename;bits=parts(n);mode=stat.S_IFMT(i.external_attr>>16);key='/'.join(bits).casefold()
                    if n!=i.filename or '\x00' in n or key in seen or i.flag_bits&1 or mode not in (0,stat.S_IFREG,stat.S_IFDIR) or (mode==stat.S_IFDIR and not i.is_dir()) or (mode==stat.S_IFREG and i.is_dir()) or i.compress_type not in (zipfile.ZIP_STORED,zipfile.ZIP_DEFLATED):raise ValueError('invalid wheel entry')
                    seen.add(key)
                    for j in range(1,len(bits)+1):
                        rel='/'.join(bits[:j]);k=unicodedata.normalize('NFC',rel).casefold();kind='dir' if j<len(bits) or i.is_dir() else 'file'
                        if k in paths and paths[k]!=(rel,kind):raise ValueError('wheel path collision')
                        paths[k]=(rel,kind)
                    top=bits[0];low=n.lower();base=top.split('.')[0].casefold()
                    if top.endswith('.data') or base in reserved or base.startswith('_avs_') or re.search(r'\.(so(?:\.|$)|pyd$|dll$|dylib$|a$|exe$|pth$|pyc$|pyo$)',low):raise ValueError('unsupported/native/shadowing wheel file: '+n)
                    if base in owners and owners[base]!=w['name']:raise ValueError('wheel namespace collision')
                    owners[base]=w['name']
                    if i.is_dir():
                        if i.file_size:raise ValueError('directory payload')
                        continue
                    if len(bits)==2 and top.endswith('.dist-info'):
                        if bits[1]=='METADATA':metadata.append(i)
                        if bits[1]=='WHEEL':wheelmeta.append(i)
                    total+=i.file_size
                    if i.file_size>WHEEL493 or total>TOTAL493:raise ValueError('wheel expansion limit')
                    out=site.joinpath(*bits);out.parent.mkdir(parents=True,exist_ok=True)
                    with z.open(i) as src,out.open('xb') as dst:
                        shutil.copyfileobj(src,dst,1024*1024)
                    if out.stat().st_size!=i.file_size:raise ValueError('wheel expanded size mismatch')
                    with out.open('rb') as probe:magic=probe.read(4)
                    if magic in (b'\x7fELF',b'\xfe\xed\xfa\xce',b'\xce\xfa\xed\xfe',b'\xfe\xed\xfa\xcf',b'\xcf\xfa\xed\xfe') or (magic.startswith(b'MZ') and i.file_size>64):raise ValueError('native binary in pure wheel')
                    if low.endswith('.py'):
                        if i.file_size>16*1024**2:raise ValueError('Python source limit')
                        compile(out.read_bytes(),n,'exec',dont_inherit=True)
                if len(metadata)!=1 or len(wheelmeta)!=1 or any(i.file_size>512*1024 for i in metadata+wheelmeta):raise ValueError('wheel metadata missing')
                msg=BytesParser().parsebytes(z.read(metadata[0]));wm=BytesParser().parsebytes(z.read(wheelmeta[0]))
                if canonicalize_name(msg.get('Name',''))!=w['name'] or str(Version(msg.get('Version','')))!=w['version'] or wm.get('Root-Is-Purelib','').lower()!='true' or metadata[0].filename.split('/')[0]!=wheelmeta[0].filename.split('/')[0]:raise ValueError('wheel identity/purelib mismatch')
                tags=set().union(*(parse_tag(t) for t in wm.get_all('Tag',[])))
                if tags!=parse_wheel_filename(w['filename'])[3]:raise ValueError('wheel tag mismatch')
                actual=meta493(dict(requires_dist=msg.get_all('Requires-Dist',[]),provides_extra=msg.get_all('Provides-Extra',[]),requires_python=msg.get('Requires-Python')))
                if actual!=plan['metadata'][w['name']]:raise ValueError('wheel dependency metadata differs from PyPI')
            if digest(f)!=w['sha256']:raise ValueError('wheel changed during staging')
        issues=dependency_report(roots,[*sites513(req),site],identity['frontend_version'])
        if req.get('registry513') is True and context493(req)[0]!=identity:raise ValueError('Registry dependency identity changed during staging')
        receipt=dict(id=pid,plan=plan,files=inventory(site),issues=issues,executed=False,runtime_ready=False,code_policy='data-only')
        (temp/'receipt.json').write_text(json.dumps(receipt,sort_keys=True),encoding='utf8')
        if dest.exists() or dest.is_symlink():
            if dest.is_symlink() or read_json(dest/'receipt.json',16*1024**2)!=receipt or inventory(dest/'site')!=receipt['files']:raise ValueError('existing mobile dependency set altered; not overwritten')
        else:temp.rename(dest)
        fd,p=tempfile.mkstemp(prefix='.ready-',dir=store)
        try:
            with os.fdopen(fd,'w',encoding='utf8') as o:json.dump(dict(id=pid),o);o.flush();os.fsync(o.fileno())
            os.replace(p,store/'ready.json')
        finally:
            if os.path.exists(p):os.unlink(p)
        return dict(id=pid,packages=len(plan['wheels']),issues=issues,blockers=plan['issues'],executed=False,runtime_ready=False,code_policy='data-only',commit=identity['commit'],**({'registry_sha513':identity['registry_sha513']} if 'registry_sha513' in identity else {}))
    finally:
        if temp.exists():shutil.rmtree(temp)

def status493(req):
    identity,_,_,store=context493(req);p=store/'ready.json'
    if not p.exists() and not p.is_symlink():return dict(id=None)
    pid=read_json(p,1024)['id']
    if not HEX.fullmatch(pid):raise ValueError('invalid mobile receipt')
    dest=store/pid
    if dest.is_symlink():raise ValueError('invalid mobile cache')
    row=read_json(dest/'receipt.json',16*1024**2)
    if row['plan']['identity']!=identity:return dict(id=None)
    if row['id']!=pid or stable493(row['plan'])!=pid or inventory(dest/'site')!=row['files']:raise ValueError('mobile dependency set altered')
    return dict(id=pid,packages=len(row['plan']['wheels']),issues=row['issues'],blockers=row['plan']['issues'],executed=False,runtime_ready=False,code_policy='data-only',commit=identity['commit'],**({'registry_sha513':identity['registry_sha513']} if 'registry_sha513' in identity else {}))

def dispatch(raw):
    try:
        req=json.loads(raw);op=req['op']
        if op=='mobile_metadata493':result=metadata493(req)
        elif op=='mobile_context493':result=context_snapshot493(req)
        elif op=='mobile_plan493':result=plan493(req)
        elif op=='mobile_stage493':result=stage493(req)
        elif op=='mobile_status493':result=status493(req)
        else:return dispatch492(raw)
        return json.dumps(dict(ok=True,recipe=result),ensure_ascii=False)
    except Exception as e:return json.dumps(dict(ok=False,error=str(e)[:1000]),ensure_ascii=False)
