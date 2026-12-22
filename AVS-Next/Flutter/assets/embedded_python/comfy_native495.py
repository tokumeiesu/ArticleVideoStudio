"""Unified mobile closure and data-only native staging. No import or dlopen."""
if 'target494' not in globals():
    from comfy_native494 import (target494,compatible494,wheel494,audit_android494,context494,dispatch as dispatch494)
    from comfy_mobile493 import (context493,status493,stable493,meta493,wheel493,solve493,Need493,read_json,plain,digest,parts,inventory,bundled_sites492,sites513,HEX,WHEEL493,TOTAL493,manager_mode515)
    from _avs_packaging_e11c.utils import canonicalize_name,parse_wheel_filename
    from _avs_packaging_e11c.version import Version
    from _avs_packaging_e11c.specifiers import SpecifierSet
    from _avs_packaging_e11c.tags import parse_tag
else:
    dispatch494=dispatch
import json,os,re,shutil,stat,sys,tempfile,unicodedata,zipfile
from pathlib import Path
from email.parser import BytesParser


def context495(req):
    identity,roots,fixed,pure=context493(req)
    if req.get('registry513') is True or manager_mode515(req):
        t=target494();env=dict(identity['environment'])
        env.update(sys_platform=t['os'],python_version='.'.join(map(str,t['python'])),python_full_version=t['python_full_version'],platform_machine='aarch64' if t['os']=='android' else 'arm64',platform_system='Android' if t['os']=='android' else 'iOS')
        ctx=dict(identity=identity,pure_id=None,target=t,environment=env,fixed_sha256=stable493(fixed))
        store=pure.parent/('mobile-manager-registry-closure524' if req.get('manager_registry524') is True else 'mobile-manager-closure515' if manager_mode515(req) else 'mobile-registry-closure514')
        if store.is_symlink() or store.exists() and not store.is_dir():raise ValueError('invalid Registry closure store')
        store.mkdir(exist_ok=True)
        return ctx,roots,fixed,store,None
    prior=status493(req)
    if not prior.get('id'):raise ValueError('verified pure candidate required')
    receipt=read_json(pure/prior['id']/'receipt.json',16*1024**2)
    # The pre-existing pure set is pinned, not silently replaced by native closure.
    fixed=dict(fixed)
    for w in receipt['plan']['wheels']:
        n=w['name']
        if n in fixed:raise ValueError('duplicate pure distribution')
        fixed[n]=dict(version=w['version'],**receipt['plan']['metadata'][n])
    t=target494();env=dict(identity['environment'])
    env.update(sys_platform=t['os'],python_version='.'.join(map(str,t['python'])),python_full_version=t['python_full_version'],platform_machine='aarch64' if t['os']=='android' else 'arm64',platform_system='Android' if t['os']=='android' else 'iOS')
    ctx=dict(identity=identity,pure_id=prior['id'],target=t,environment=env,fixed_sha256=stable493(fixed))
    store=pure.parent/'mobile-closure495'
    if store.is_symlink() or store.exists() and not store.is_dir():raise ValueError('invalid closure store')
    store.mkdir(exist_ok=True)
    return ctx,roots,fixed,store,pure/prior['id']/'site'


def candidate495(f,n,v,t,env):
    return wheel493(f,n,v,env) or wheel494(f,n,v,t)


def kind495(w,t):
    tags=parse_wheel_filename(w['filename'])[3]
    if any(compatible494(tag,t) for tag in tags):return 'native'
    return 'pure'


def metadata495(req):
    ctx,*_=context495(req);t=ctx['target'];env=ctx['environment'];n=req['name'];v=req.get('version')
    if not re.fullmatch(r'[a-z0-9][a-z0-9-]{0,79}',n):raise ValueError('invalid distribution name')
    if req['raw'] is None and v is None:return dict(versions=[])
    raw=json.loads(req['raw']);info=raw['info']
    if canonicalize_name(info['name'])!=n:raise ValueError('catalog identity mismatch')
    if v is None:
        rows=raw['releases'];versions=[]
        if len(rows)>4096:raise ValueError('catalog limit')
        for version,files in rows.items():
            try:
                if str(Version(version))==version and re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9.!+_-]{0,63}',version) and any(candidate495(f,n,version,t,env) for f in files):versions.append(version)
            except ValueError:continue
        return dict(versions=sorted(versions,key=Version,reverse=True))
    if str(Version(info['version']))!=v:raise ValueError('release identity mismatch')
    choices=[w for f in raw['urls'] if (w:=candidate495(f,n,v,t,env))]
    meta=meta493(info)
    if not SpecifierSet(meta['requires_python']).contains(env['python_full_version'],prereleases=True):choices=[]
    # Prefer pure wheel when both forms exist, then exact ABI to stable ABI.
    choices.sort(key=lambda w:(kind495(w,t)!='pure',not any(tag.abi==t['abi'] for tag in parse_wheel_filename(w['filename'])[3]),w['filename']))
    return dict(release=dict(wheel=choices[0] if choices else None,**meta))


def plan495(req):
    ctx,roots,fixed,_,_=context495(req)
    try:result=solve493(roots,fixed,ctx['identity']['frontend_version'],req.get('catalog',{}),req.get('releases',{}),ctx['environment'],strict_fixed=True)
    except Need493 as e:return dict(state='metadata',name=e.name,version=e.version)
    rows=[]
    for w in result['wheels']:
        k=kind495(w,ctx['target'])
        # Revalidate normalized wheel descriptor before it can become a path.
        raw=dict(filename=w['filename'],size=w['size'],digests={'sha256':w['sha256']},url=w['url'],packagetype='bdist_wheel',yanked=False)
        if candidate495(raw,w['name'],w['version'],ctx['target'],ctx['environment'])!=w:raise ValueError('invalid closure wheel descriptor')
        rows.append(dict(name=w['name'],wheel=w,kind=k,state='signed-build-required' if k=='native' and ctx['target']['os']=='ios' else 'archive-candidate'))
    blockers=[x.replace('no compatible pure wheel (native/build required or unavailable):','no compatible mobile wheel:') for x in result['issues']]
    for n in sorted({r['name'] for r in rows} & set(fixed)):raise ValueError('fixed package collision: '+n)
    plan=dict(context=ctx,rows=rows,metadata=result['metadata'],extras=result['extras'],blockers=blockers)
    return dict(state='draft',plan=plan,id=stable493(plan))


def extract495(p,w,kind,t,site,owners,reserved):
    if not plain(p) or p.stat().st_size!=w['size'] or digest(p)!=w['sha256']:raise ValueError('closure wheel hash/size mismatch')
    native=audit_android494(p,w,t) if kind=='native' else None
    seen=set();paths={};metadata=[];wm=[];total=0
    with zipfile.ZipFile(p) as z:
        infos=z.infolist()
        if not infos or len(infos)>30000:raise ValueError('wheel entry count')
        for i in infos:
            n=i.orig_filename;bits=parts(n);key=unicodedata.normalize('NFC','/'.join(bits)).casefold();mode=stat.S_IFMT(i.external_attr>>16)
            if n!=i.filename or key in seen or i.flag_bits&1 or mode not in (0,stat.S_IFREG,stat.S_IFDIR) or (mode==stat.S_IFDIR and not i.is_dir()) or (mode==stat.S_IFREG and i.is_dir()) or i.compress_type not in (zipfile.ZIP_STORED,zipfile.ZIP_DEFLATED):raise ValueError('invalid closure wheel entry')
            seen.add(key)
            for j in range(1,len(bits)+1):
                rel='/'.join(bits[:j]);k=unicodedata.normalize('NFC',rel).casefold();typ='dir' if j<len(bits) or i.is_dir() else 'file'
                if k in paths and paths[k]!=(rel,typ):raise ValueError('wheel path collision')
                paths[k]=(rel,typ)
            top=bits[0];base=top.split('.')[0].casefold();low=n.lower()
            if top.endswith('.data') or base in reserved or base.startswith('_avs_') or re.search(r'\.(pth|pyc|pyo|exe|dll|pyd|dylib|a)$',low):raise ValueError('unsupported/shadowing closure wheel: '+n)
            if base in owners and owners[base]!=w['name']:raise ValueError('closure namespace collision: '+base)
            owners[base]=w['name']
            if i.is_dir():
                if i.file_size:raise ValueError('directory payload')
                continue
            total+=i.file_size
            if i.file_size>WHEEL493 or total>TOTAL493:raise ValueError('wheel expansion limit')
            if len(bits)==2 and top.endswith('.dist-info'):
                if bits[1]=='METADATA':metadata.append(i)
                if bits[1]=='WHEEL':wm.append(i)
            out=site.joinpath(*bits);out.parent.mkdir(parents=True,exist_ok=True)
            with z.open(i) as src,out.open('xb') as dst:shutil.copyfileobj(src,dst,1024*1024)
            if out.stat().st_size!=i.file_size:raise ValueError('expanded size mismatch')
            with out.open('rb') as f:magic=f.read(4)
            if kind=='pure' and (re.search(r'\.so(?:\.|$)',low) or magic in (b'\x7fELF',b'\xfe\xed\xfa\xce',b'\xce\xfa\xed\xfe',b'\xfe\xed\xfa\xcf',b'\xcf\xfa\xed\xfe',b'\xca\xfe\xba\xbe') or magic.startswith(b'MZ')):raise ValueError('native binary in pure closure wheel')
            if low.endswith('.py'):
                if i.file_size>16*1024**2:raise ValueError('Python source limit')
                compile(out.read_bytes(),n,'exec',dont_inherit=True)
        if len(metadata)!=1 or len(wm)!=1 or any(i.file_size>512*1024 for i in metadata+wm):raise ValueError('closure metadata missing')
        msg=BytesParser().parsebytes(z.read(metadata[0]));wheel=BytesParser().parsebytes(z.read(wm[0]))
        if canonicalize_name(msg.get('Name',''))!=w['name'] or str(Version(msg.get('Version','')))!=w['version'] or wheel.get('Root-Is-Purelib','').lower()!=('true' if kind=='pure' else 'false') or metadata[0].filename.split('/')[0]!=wm[0].filename.split('/')[0]:raise ValueError('closure wheel identity mismatch')
        if set().union(*(parse_tag(tag) for tag in wheel.get_all('Tag',[])))!=parse_wheel_filename(w['filename'])[3]:raise ValueError('closure tag mismatch')
        meta=meta493(dict(requires_dist=msg.get_all('Requires-Dist',[]),provides_extra=msg.get_all('Provides-Extra',[]),requires_python=msg.get('Requires-Python')))
    if digest(p)!=w['sha256']:raise ValueError('wheel changed during extraction')
    return dict(metadata=meta,binaries=native['binaries'] if native else {},expanded_bytes=total)


def link_report495(audits):
    # Basename inventory only; cannot establish linker namespaces or actual SONAME.
    names={};needed=set();unaligned=[]
    for a in audits.values():
        for p,b in a['binaries'].items():
            names.setdefault(p.rsplit('/',1)[-1],[]).append(p);needed.update(b['needed'])
            if not b['page16k_segments']:unaligned.append(p)
    return dict(unresolved_names=sorted(needed-set(names)),ambiguous_names=sorted(n for n,ps in names.items() if len(ps)>1),non16k=sorted(unaligned),loader_verified=False)


def report495(row):
    plan=row['plan'];result=dict(id=row['id'],commit=plan['context']['identity']['commit'],target=plan['context']['target'],rows=plan['rows'],audits=row['audits'],blockers=plan['blockers'],link_report=row['link_report'],executed=False,runtime_ready=False,code_policy='data-only',staged_files=len(row['files']),signed_build_inputs=[r['wheel'] for r in plan['rows'] if r['state']=='signed-build-required'])
    identity=plan['context']['identity']
    if 'registry_sha513' in identity:
        result.update(registry_sha513=identity['registry_sha513'],closure_receipt514=stable493(row),packages=len(plan['rows']),issues=(["16 KiB ELF alignment required: "+n for n in row['link_report']['non16k']]+["signed iOS build required: "+w['name'] for w in result['signed_build_inputs']]),registry_native514=True)
        if result['signed_build_inputs']:
            result['ios_lock']=dict(schema=1,commit=result['commit'],closure_id=result['id'],target=result['target'],blockers=result['blockers'],wheels=result['signed_build_inputs'])
    if identity.get('manager515') is True:
        result.update(manager515=True,closure_receipt514=stable493(row),packages=len(plan['rows']),issues=(["16 KiB ELF alignment required: "+n for n in row['link_report']['non16k']]+["signed iOS build required: "+w['name'] for w in result['signed_build_inputs']]))
        if result['signed_build_inputs']:
            result['ios_lock']=dict(schema=1,commit=result['commit'],closure_id=result['id'],target=result['target'],blockers=result['blockers'],wheels=result['signed_build_inputs'])
    return result


def status495(req):
    ctx,_,_,store,_=context495(req);pointer=store/'ready.json'
    if not pointer.exists() and not pointer.is_symlink():return dict(id=None)
    pid=read_json(pointer,1024)['id']
    if not HEX.fullmatch(pid):raise ValueError('invalid closure pointer')
    dest=store/pid
    if dest.is_symlink():raise ValueError('invalid closure directory')
    row=read_json(dest/'receipt.json',32*1024**2)
    if row['plan']['context']!=ctx:return dict(id=None)
    if row['id']!=pid or stable493(row['plan'])!=pid or inventory(dest/'site')!=row['files']:raise ValueError('closure candidate altered')
    return report495(row)


def stage495(req):
    ctx,_,_,store,pure=context495(req);draft=plan495(req)
    if draft.get('state')!='draft' or draft['id']!=req['id'] or draft['plan']!=req['plan']:raise ValueError('closure plan changed')
    plan=draft['plan'];pid=draft['id'];name=req['stage']
    if not re.fullmatch(r'\.native-download-[A-Za-z0-9_-]{1,64}',name):raise ValueError('invalid closure stage')
    download=store.parent/name
    if download.is_symlink() or not download.is_dir():raise ValueError('invalid closure download directory')
    temp=Path(tempfile.mkdtemp(prefix='.verify-',dir=store));site=temp/'site';site.mkdir();dest=store/pid
    try:
        reserved={p.name.split('.')[0].casefold() for p in (store.parent/'prepared480/tree').iterdir()}|{n.casefold() for n in sys.stdlib_module_names}|{'_avs_packaging_e11c'}
        for p in [*(sites513(req) if req.get('registry513') is True or manager_mode515(req) else bundled_sites492()),*([pure] if pure is not None else [])]:reserved.update(x.name.split('.')[0].casefold() for x in p.iterdir())
        owners={};audits={};total=0
        for r in plan['rows']:
            if r['state']=='signed-build-required':continue
            w=r['wheel'];a=extract495(download/w['filename'],w,r['kind'],ctx['target'],site,owners,reserved)
            if a['metadata']!=plan['metadata'][r['name']]:raise ValueError('closure wheel metadata differs from release metadata')
            total+=a['expanded_bytes']
            if total>TOTAL493:raise ValueError('closure expansion limit')
            audits[w['filename']]=a
        if (req.get('registry513') is True or manager_mode515(req)) and context495(req)[0]!=ctx:raise ValueError('Registry closure identity changed during staging')
        row=dict(id=pid,plan=plan,audits=audits,files=inventory(site),link_report=link_report495(audits))
        (temp/'receipt.json').write_text(json.dumps(row,sort_keys=True),encoding='utf8')
        if dest.exists() or dest.is_symlink():
            if dest.is_symlink() or read_json(dest/'receipt.json',32*1024**2)!=row or inventory(dest/'site')!=row['files']:raise ValueError('existing closure candidate altered')
        else:temp.rename(dest)
        fd,path=tempfile.mkstemp(prefix='.ready-',dir=store)
        try:
            with os.fdopen(fd,'w',encoding='utf8') as f:json.dump(dict(id=pid),f);f.flush();os.fsync(f.fileno())
            os.replace(path,store/'ready.json')
        finally:
            if os.path.exists(path):os.unlink(path)
        return report495(row)
    finally:
        if temp.exists():shutil.rmtree(temp)


def dispatch(raw):
    try:
        req=json.loads(raw);op=req['op'];fn={'mobile_closure_metadata495':metadata495,'mobile_closure_plan495':plan495,'mobile_closure_stage495':stage495,'mobile_closure_status495':status495}.get(op)
        if fn is None:return dispatch494(raw)
        return json.dumps(dict(ok=True,recipe=fn(req)),ensure_ascii=False)
    except Exception as e:return json.dumps(dict(ok=False,error=str(e)[:1000]),ensure_ascii=False)
