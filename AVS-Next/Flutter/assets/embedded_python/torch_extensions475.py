"""Explicitly pinned auxiliary desktop wheels, bound to a verified torch bundle.
Metadata and extraction never import package code. Runtime is NOT a sandbox.
No pip, source builds, startup hooks or package replacement.
"""
import hashlib, json, os, re, shutil, stat, sys, tempfile, time, zipfile
from pathlib import Path
from email.parser import BytesParser
from urllib.parse import urlsplit, unquote
from _avs_packaging_e11c.tags import sys_tags, parse_tag
from _avs_packaging_e11c.utils import parse_wheel_filename, canonicalize_name
from _avs_packaging_e11c.requirements import Requirement
from _avs_packaging_e11c.specifiers import SpecifierSet
from _avs_packaging_e11c.version import Version
from avs_dependencies_e11c import validate
from native_torch import abi, safe_component, digest, response, ROOTS

MAX_WHEEL=256*1024**2
MAX_TOTAL=1024**3
MAX_EXPANDED=2*1024**3
MAX_FILES=60000
BLOCKED={'torch','torchvision','torchaudio','triton','pytorch-triton','torchgen','functorch'}|set(ROOTS)

def split_requirements(text):
    if not isinstance(text,str) or len(text.encode())>64000:raise ValueError('invalid requirements')
    parts=re.split(r'\n[ \t]*\[extensions\][ \t]*\n',text.replace('\r\n','\n'))
    if len(parts)>2:raise ValueError('duplicate [extensions] section')
    return parts[0],parts[1] if len(parts)==2 else None

def pins(text):
    result={}
    for line in text.splitlines():
        line=line.strip()
        if not line or line.startswith('#'):continue
        if len(line)>300:raise ValueError('extension requirement length')
        r=Requirement(line);n=canonicalize_name(r.name);ss=list(r.specifier)
        if r.url or r.extras or r.marker or len(ss)!=1 or ss[0].operator!='==' or '*' in ss[0].version or n in BLOCKED or n in result:raise ValueError('extension requires unique exact package==version: '+line)
        result[n]=str(Version(ss[0].version))
    if not 1<=len(result)<=64:raise ValueError('1..64 exact extension pins required')
    return result

def entry(d):
    if not isinstance(d,dict) or set(d)!={'name','version','filename','sha256','url','size'} or not isinstance(d['filename'],str) or not re.fullmatch(r'[A-Za-z0-9_.+!-]{1,200}\.whl',d['filename']) or not isinstance(d['sha256'],str) or not re.fullmatch(r'[a-f0-9]{64}',d['sha256']) or type(d['size']) is not int or not 1<=d['size']<=MAX_WHEEL:raise ValueError('invalid extension descriptor')
    n,v,_,tags=parse_wheel_filename(d['filename']);u=urlsplit(d['url'])
    if n!=d['name'] or str(v)!=d['version'] or n in BLOCKED or not tags.intersection(sys_tags()) or u.scheme!='https' or u.netloc!='files.pythonhosted.org' or not u.path.startswith('/packages/') or unquote(u.path.rsplit('/',1)[-1])!=d['filename'] or u.query or u.fragment:raise ValueError('extension ABI/identity/URL mismatch')
    return d

def entries(lock):
    if not isinstance(lock,dict) or set(lock)!={'schema','abi','packages'} or lock['schema']!=1 or lock['abi']!=abi() or not isinstance(lock['packages'],list) or not 1<=len(lock['packages'])<=64:raise ValueError('invalid extension lock')
    result={}
    for d in lock['packages']:
        entry(d);n=d['name']
        if n in result:raise ValueError('duplicate extension')
        result[n]=d
    if sum(d['size'] for d in result.values())>MAX_TOTAL:raise ValueError('extension download budget exceeded')
    return result

def plan(text,release,base_versions):
    ranks={t:i for i,t in enumerate(sys_tags())};ds=[];metadata={}
    for n,v in sorted(pins(text).items()):
        if n in base_versions:raise ValueError('extension replaces base package: '+n)
        raw=release(n,v);info=raw['info'];matches=[]
        if canonicalize_name(info['name'])!=n or str(Version(info['version']))!=v:raise ValueError('extension release identity mismatch')
        for f in raw['urls']:
            try:
                if f.get('packagetype')!='bdist_wheel' or f.get('yanked') is not False:continue
                d=entry(dict(name=n,version=v,filename=f['filename'],sha256=f['digests']['sha256'],url=f['url'],size=f['size']))
                if not SpecifierSet(f.get('requires_python') or '').contains('.'.join(map(str,sys.version_info[:3])),prereleases=True):continue
                matches.append((min(ranks[t] for t in parse_wheel_filename(d['filename'])[3] if t in ranks),d['filename'],d))
            except (ValueError,TypeError,KeyError):continue
        if not matches:raise ValueError('no compatible extension wheel: '+n)
        ds.append(sorted(matches,key=lambda x:x[:2])[0][2]);metadata[n]=dict(requires_python=info.get('requires_python') or 'unspecified',requires_dist=info.get('requires_dist') or [])
    lock=dict(schema=1,abi=abi(),packages=ds);validate(entries(lock),metadata,external_versions=base_versions);return lock

def acquire(d,cache):
    entry(d);cache.mkdir(parents=True,exist_ok=True)
    if cache.is_symlink():raise ValueError('extension cache symlink')
    p=cache/(d['sha256']+'.whl')
    if p.is_symlink() or p.exists() and not p.is_file():raise ValueError('invalid cached extension')
    if p.is_file() and p.stat().st_size==d['size'] and digest(p)==d['sha256']:return
    fd,tmp=tempfile.mkstemp(prefix='.extension-',dir=cache)
    try:
        with os.fdopen(fd,'wb') as out,response(d['url']) as r:
            if r.status!=200 or r.headers.get('Content-Encoding','identity').lower()!='identity' or int(r.headers.get('Content-Length',d['size']))!=d['size']:raise ValueError('extension HTTP receipt mismatch')
            count=0;h=hashlib.sha256();deadline=time.monotonic()+1200
            while True:
                if time.monotonic()>deadline:raise TimeoutError('extension download timeout')
                b=r.read(1024**2)
                if not b:break
                count+=len(b)
                if count>d['size']:raise ValueError('extension size mismatch')
                h.update(b);out.write(b)
            if count!=d['size'] or h.hexdigest()!=d['sha256']:raise ValueError('extension hash/size mismatch')
            out.flush();os.fsync(out.fileno())
        os.replace(tmp,p)
    finally:
        if os.path.exists(tmp):os.unlink(tmp)

def inspect(lock,cache,base_versions,reserved,site=None,extras477=None):
    """Verify archive bytes, metadata, namespace and dependency closure.
    Optional extraction into an empty job-owned directory; no import hooks.
    """
    es=entries(lock);owners={};metadata={};budget=0;count=0;files=set()
    if cache.is_symlink():raise ValueError('extension cache symlink')
    reserved={x.casefold() for x in reserved|set(sys.stdlib_module_names)|set(sys.modules)|{'avs_dependencies_e11c','avs_graph_e11c4c','dependency_setup','native_numpy','native_torch','torch_extensions475','sitecustomize','usercustomize'}}
    if site is not None and (site.is_symlink() or not site.is_dir() or any(site.iterdir())):raise ValueError('extension staging directory not empty')
    for n,d in es.items():
        if n in base_versions:raise ValueError('extension replaces base package')
        p=cache/(d['sha256']+'.whl')
        if p.is_symlink() or not p.is_file() or p.stat().st_size!=d['size'] or digest(p)!=d['sha256']:raise ValueError('missing or altered extension: '+n)
        with zipfile.ZipFile(p) as z:
            rows=z.infolist();local=set();skipped=set();meta=d['filename'].split('-')[0]+'-'+d['filename'].split('-')[1]+'.dist-info';tags=parse_wheel_filename(d['filename'])[3]
            for f in rows:
                parts=f.filename.rstrip('/').split('/');key='/'.join(parts).casefold();mode=stat.S_IFMT(f.external_attr>>16);top=parts[0];count+=1;budget+=f.file_size
                if count>MAX_FILES or budget>MAX_EXPANDED or f.file_size>MAX_WHEEL or len(f.filename)>512 or any(not safe_component(x) for x in parts) or key in local or mode not in (0,stat.S_IFREG,stat.S_IFDIR) or (mode==stat.S_IFDIR and not f.is_dir()):raise ValueError('unsafe or oversized extension archive')
                local.add(key)
                # As with the fixed torch bundle, never install wheel CLI scripts.
                if top==meta.removesuffix('.dist-info')+'.data' and len(parts)>1 and parts[1]=='scripts':
                    skipped.add(f.filename);continue
                if f.filename.lower().endswith(('.pth','.pyc','.pyo','.exe','.bat','.cmd','.ps1')) or top.endswith('.data'):raise ValueError('extension startup/scripts/data layout unsupported')
                if top!=meta:
                    # Package folders, single modules, native extension modules, and bundled .libs.
                    module=top.split('.')[0].casefold()
                    if not re.fullmatch(r'[a-z_][a-z0-9_]*',module) or module.startswith('_avs_') or module in reserved or top.endswith('.dist-info'):raise ValueError('extension shadows runtime: '+top)
                    if module in owners and owners[module]!=n:raise ValueError('extension namespace collision: '+top)
                    owners[module]=n
                if not f.is_dir():
                    if key in files:raise ValueError('extension file collision')
                    files.add(key)
            for k in ('METADATA','WHEEL','RECORD'):
                if meta+'/'+k not in z.namelist():raise ValueError('extension metadata missing')
            for k in ('METADATA','WHEEL'):
                if z.getinfo(meta+'/'+k).file_size>2*1024**2:raise ValueError('extension metadata too large')
            m=BytesParser().parsebytes(z.read(meta+'/METADATA'));w=BytesParser().parsebytes(z.read(meta+'/WHEEL'))
            if canonicalize_name(m.get('Name',''))!=n or str(Version(m.get('Version','')))!=d['version'] or set().union(*(parse_tag(t) for t in w.get_all('Tag',[])))!=tags:raise ValueError('extension metadata/tag mismatch')
            metadata[n]=dict(requires_python=m.get('Requires-Python') or 'unspecified',requires_dist=m.get_all('Requires-Dist',[]),provides_extra=m.get_all('Provides-Extra',[]))
            if site is not None:
                for f in rows:
                    if f.is_dir() or f.filename in skipped:continue
                    dest=site.joinpath(*f.filename.split('/'));dest.parent.mkdir(parents=True,exist_ok=True)
                    with z.open(f) as src,dest.open('xb') as out:shutil.copyfileobj(src,out,1024**2)
            elif z.testzip() is not None:raise ValueError('extension CRC mismatch')
    validate477(es,metadata,base_versions,extras477)
    return {n:d['version'] for n,d in es.items()},set(owners)


def auto_requirements476(text):
    """Explicit automatic mode. First section is the pure node package(s),
    second contains optional auxiliary constraints. No pip or source builds."""
    if not isinstance(text,str) or len(text.encode())>64000:raise ValueError('invalid requirements')
    parts=re.split(r'(?m)^[ \t]*\[extensions-auto\][ \t]*(?:\n|$)',text.replace('\r\n','\n'))
    if len(parts)==1:return None
    if len(parts)!=2:raise ValueError('duplicate [extensions-auto] section')
    def parse477(value):
        from _avs_packaging_e11c.markers import default_environment
        env=default_environment();env['extra']='';result=[]
        for line in value.removeprefix('\ufeff').splitlines():
            line=re.split(r'\s+#',line.strip(),maxsplit=1)[0].strip()
            if not line or line.startswith('#'):continue
            if len(line)>300 or line.startswith('-') or line.endswith('\\'):raise ValueError('unsupported auto requirements line')
            req=Requirement(line)
            if req.url:raise ValueError('direct URL unsupported')
            if req.marker and not req.marker.evaluate(environment=env):continue
            result.append(str(req))
            if len(result)>16:raise ValueError('16 active root requirement limit')
        return result
    roots,extra=map(parse477,parts)
    if not roots:raise ValueError('no active node roots')
    return roots,extra


def extras_map477(raw,allowed):
    if not isinstance(raw,dict) or not raw or len(raw)>80:raise ValueError('invalid requested extras lock')
    result={}
    for name,values in raw.items():
        if name not in allowed or not isinstance(values,list) or not 1<=len(values)<=16 or any(not isinstance(x,str) or not re.fullmatch(r'[a-z0-9][a-z0-9-]{0,79}',x) for x in values) or values!=sorted(set(values)):raise ValueError('invalid requested extras lock')
        result[name]=set(values)
    return result


def active_requirements477(raws,requested,env):
    if not isinstance(raws,list) or len(raws)>128:raise ValueError('dependency metadata limit')
    for raw in raws:
        if not isinstance(raw,str) or not 1<=len(raw)<=300:raise ValueError('invalid auto requirement length')
        req=Requirement(raw)
        if req.marker and not any(req.marker.evaluate(environment=dict(env,extra=x)) for x in ['']+sorted(requested)):continue
        name=canonicalize_name(req.name)
        if req.url or not re.fullmatch(r'[a-z0-9][a-z0-9-]{0,79}',name):raise ValueError('unsupported auto requirement: '+raw)
        extras={canonicalize_name(x) for x in req.extras}
        if len(extras)>16 or any(not re.fullmatch(r'[a-z0-9][a-z0-9-]{0,79}',x) for x in extras):raise ValueError('unsupported extra name')
        yield name,req.specifier,extras


def declared_extras477(info):
    values=info.get('provides_extra') or []
    if not isinstance(values,list) or len(values)>128 or any(not isinstance(x,str) or len(x)>80 for x in values):raise ValueError('invalid Provides-Extra metadata')
    return {canonicalize_name(x) for x in values}


def pure_metadata477(path,info):
    with zipfile.ZipFile(path) as z:
        m=BytesParser().parsebytes(z.read(next(x for x in z.namelist() if x.endswith('.dist-info/METADATA') and x.count('/')==1)))
    return dict(info,provides_extra=m.get_all('Provides-Extra',[]))


def validate477(es,metadata,external,extras):
    # Old locks retain the exact legacy validator. Explicit extras locks use
    # actual wheel metadata and require every active extra edge to be locked.
    if extras is None:return validate(es,metadata,external_versions=external)
    from _avs_packaging_e11c.markers import default_environment
    env=default_environment();env['extra']='';projected={}
    for n in es:
        info=metadata[n];requested=extras.get(n,set())
        if not requested<=declared_extras477(info):raise ValueError('undeclared locked extra: '+n)
        deps=[]
        for dep,spec,more in active_requirements477(info['requires_dist'],requested,env):
            if not more<=extras.get(dep,set()):raise ValueError('missing locked extra: '+dep)
            deps.append(dep+str(spec))
        projected[n]=dict(info,requires_dist=deps)
    return validate(es,projected,external_versions=external)


def auto_plan476(roots, extra, release, base_versions, *, all_wheels484=False):
    """Bounded metadata-only solver. Keep pure node roots zip-importable;
    auxiliary dependency closure uses the existing ABI-bound extension lock.
    Metadata is untrusted until the actual wheel is verified on acquisition."""
    from _avs_packaging_e11c.markers import default_environment
    env=default_environment();env['extra']='';py=env['python_full_version']
    ranks={t:i for i,t in enumerate(sys_tags())};catalog={};releases={};visits=0;requests=0
    pure=set() if all_wheels484 else {x[0] for x in active_requirements477(roots,set(),env)}
    if not all_wheels484 and (not pure or len(pure)>16 or pure & (set(base_versions)|BLOCKED|{'numpy'})):raise ValueError('invalid pure node roots')
    initial=list(active_requirements477(roots+extra,set(),env))
    def fetch(n,v=None):
        nonlocal requests
        requests+=1
        if requests>128:raise RuntimeError('automatic dependency metadata limit; narrow constraints')
        raw=release(n,v);info=raw['info']
        if canonicalize_name(info['name'])!=n or v is not None and str(Version(info['version']))!=v:raise ValueError('auto release identity mismatch')
        return raw
    def candidates(n,specs):
        if n not in catalog:
            raw=fetch(n);versions=raw['releases']
            if len(versions)>4096:raise RuntimeError('automatic release catalog limit')
            vs=[]
            for version,fs in versions.items():
                try:
                    v=Version(version)
                    if str(v)!=version or not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9.!+_-]{0,63}',version):continue
                    if not any(f.get('packagetype')=='bdist_wheel' and f.get('yanked') is False for f in fs):continue
                    vs.append(v)
                except (ValueError,TypeError):continue
            catalog[n]=sorted(set(vs),reverse=True)
        return [str(v) for v in catalog[n] if all(s.contains(v,prereleases=any(s.prereleases for s in specs)) for s in specs)][:24]
    def details(n,v):
        key=n,v
        if key in releases:return releases[key]
        raw=fetch(n,v);info=raw['info'];deps=info.get('requires_dist') or [];fs=raw['urls'];choices=[]
        if len(deps)>(32 if n in pure else 128) or len(fs)>512 or len(info.get('requires_python') or '')>200 or not SpecifierSet(info.get('requires_python') or '').contains(py,prereleases=True):releases[key]=None;return None
        for f in fs:
            try:
                if f.get('packagetype')!='bdist_wheel' or f.get('yanked') is not False:continue
                d=entry(dict(name=n,version=v,filename=f['filename'],sha256=f['digests']['sha256'],url=f['url'],size=f['size']))
                tags=parse_wheel_filename(d['filename'])[3]
                if n in pure and (d['size']>600000 or not d['filename'].endswith('-none-any.whl') or not any(t.interpreter=='py3' and t.abi=='none' and t.platform=='any' for t in tags) or d['filename'].split('-')[1]!=v):continue
                if not SpecifierSet(f.get('requires_python') or '').contains(py,prereleases=True):continue
                choices.append((min(ranks[t] for t in tags if t in ranks),d['filename'],d))
            except (ValueError,TypeError,KeyError):continue
        try:declared_extras477(info)
        except ValueError:choices=[]
        if not choices:result=None
        else:result=(min(choices,key=lambda x:x[:2])[2],None,dict(requires_python=info.get('requires_python') or 'unspecified',requires_dist=deps,provides_extra=info.get('provides_extra') or []))
        releases[key]=result;return result
    def closure(selected):
        # Recompute the closure when a later edge requests another extra on an
        # already-selected package. Deduplication also terminates cyclic metadata.
        cs={};requested={}
        def add(n,spec,more):
            values=cs.setdefault(n,set());before=len(values);values.add(str(spec));extra=requested.setdefault(n,set());old=len(extra);extra.update(more)
            if len(extra)>16:raise ValueError('extra count limit')
            return len(values)!=before or len(extra)!=old
        for n,spec,more in initial:add(n,spec,more)
        for _ in range(128):
            changed=False
            for n,item in selected.items():
                if n not in cs:continue
                info=item[2];xs=requested[n]
                if not xs<=declared_extras477(info):return None
                for dep,spec,more in active_requirements477(info['requires_dist'],xs,env):
                    if n not in pure and dep in pure:return None
                    changed=add(dep,spec,more) or changed
            if not changed:return {n:[SpecifierSet(x) for x in sorted(v)] for n,v in cs.items()},requested
        raise ValueError('extra dependency closure limit')
    def search(selected):
        nonlocal visits
        visits+=1
        if visits>1024:raise RuntimeError('automatic dependency backtracking limit; narrow constraints')
        try:closed=closure(selected)
        except ValueError:return None
        if closed is None:return None
        cs,requested=closed
        if len(set(cs)-set(base_versions)-pure)>64:return None
        for n,specs in cs.items():
            if n in base_versions:
                if requested[n] or not all(s.contains(Version(base_versions[n]),prereleases=True) for s in specs):return None
            elif n in BLOCKED:return None
            elif n in selected and not all(s.contains(Version(selected[n][0]['version']),prereleases=True) for s in specs):return None
        pending=sorted(set(cs)-set(selected)-set(base_versions),key=lambda n:(n not in pure,n))
        if not pending:
            if sum(x[0]['size'] for n,x in selected.items() if n not in pure)>MAX_TOTAL:return None
            return selected,{n:xs for n,xs in requested.items() if xs}
        n=pending[0]
        for v in candidates(n,cs[n]):
            item=details(n,v)
            if item is None:continue
            found=search({**selected,n:item})
            if found is not None:return found
        return None
    found=search({})
    if found is None:raise ValueError('no compatible automatic dependency closure; check fixed PyTorch, ABI and version constraints')
    selected,extras477=found
    ds={n:x[0] for n,x in selected.items()};meta={n:x[2] for n,x in selected.items()}
    validate477(ds,meta,base_versions,extras477 or None)
    if all_wheels484:
        ext=dict(schema=1,abi=abi(),packages=[ds[n] for n in sorted(ds)])
        if ds:entries(ext)
        return dict(wheels=ext,extras={n:sorted(xs) for n,xs in sorted(extras477.items())})
    aux={n:d for n,d in ds.items() if n not in pure}
    validate477(aux,meta,base_versions,extras477 or None)
    lock=dict(schema=1,target='desktop-py3',packages=[{k:ds[n][k] for k in ('name','version','filename','sha256')} for n in sorted(pure)])
    if aux:
        ext=dict(schema=1,abi=abi(),packages=[aux[n] for n in sorted(aux)]);entries(ext);lock['extensions475']=ext
    if extras477:lock['requested_extras477']={n:sorted(xs) for n,xs in sorted(extras477.items())}
    return lock
