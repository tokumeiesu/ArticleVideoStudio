"""Trusted planner and static frontend staging; no downloaded code execution.
On mobile this source is appended to comfy_source480 in the bundled C ABI.
"""
if 'prepare' not in globals():
    from comfy_source480 import prepare, digest, plain, read_json, parts, inventory, COMMIT, HEX
import json, os, re, shutil, stat, sys, tempfile, unicodedata, zipfile
from pathlib import Path
from email.parser import BytesParser
from importlib.metadata import distributions
from _avs_packaging_e11c.requirements import Requirement
from _avs_packaging_e11c.markers import default_environment
from _avs_packaging_e11c.utils import canonicalize_name
from _avs_packaging_e11c.version import Version
from _avs_packaging_e11c.specifiers import SpecifierSet

FRONT='comfyui-frontend-package'
PREFIX='comfyui_frontend_package/static/'
WHEEL_LIMIT=512*1024**2
STATIC_LIMIT=2*1024**3

def dependency_report(requirements, sites, frontend_version):
    """Check actual distribution metadata, including transitive extras, without imports."""
    env=default_environment();found={};issues=[]
    for d in distributions(path=[str(x) for x in sites]):
        n=canonicalize_name(d.metadata['Name']);v=d.version
        if n in found:raise ValueError('duplicate distribution: '+n)
        found[n]=d
    todo=[(x,'') for x in requirements];seen=set()
    while todo:
        raw,extra=todo.pop(0)
        if len(seen)>10000:raise ValueError('dependency closure limit')
        if (raw,extra) in seen:continue
        seen.add((raw,extra))
        try:r=Requirement(re.split(r'\s+#',raw,maxsplit=1)[0].strip())
        except Exception:issues.append('unsupported: '+raw);continue
        if r.marker and not r.marker.evaluate(environment=dict(env,extra=extra)):continue
        n=canonicalize_name(r.name)
        if r.url:issues.append('unsupported URL: '+raw);continue
        if n=='comfyui-frontend-package' and n not in found and not r.extras and r.specifier.contains(frontend_version,prereleases=True):continue
        d=found.get(n)
        if d is None:issues.append('missing: '+raw);continue
        if not r.specifier.contains(d.version,prereleases=True):issues.append('version mismatch: '+raw+' (installed '+d.version+')');continue
        py=d.metadata.get('Requires-Python')
        if py and not SpecifierSet(py).contains(env['python_full_version'],prereleases=True):issues.append('Python mismatch: '+n)
        extras={canonicalize_name(x) for x in d.metadata.get_all('Provides-Extra',[])}
        for e in r.extras:
            if canonicalize_name(e) not in extras:issues.append('missing extra: '+n+'['+e+']')
        for dep in d.requires or []:
            todo.extend((dep,e) for e in ('',*r.extras))
    return sorted(set(issues))


def dependency_plan(requirements):
    env=default_environment();env['extra']=''
    rows=[]; pins=[]; frontend_problem=False
    for raw in requirements:
        # pip options, includes and direct URL requirements are retained, never executed.
        line=re.split(r'\s+#',raw,maxsplit=1)[0].strip()
        try:
            req=Requirement(line);name=canonicalize_name(req.name)
            active=req.marker is None or req.marker.evaluate(environment=env)
            state='inactive' if not active else 'frontend-static' if name==FRONT else 'unresolved'
            if active and req.url:state='unsupported-direct-url'
            if active and name==FRONT:
                specs=list(req.specifier)
                if req.url or req.extras or len(specs)!=1 or specs[0].operator!='==' or '*' in specs[0].version:
                    frontend_problem=True
                else:pins.append(str(Version(specs[0].version)))
            rows.append(dict(raw=raw,name=name,active=active,state=state,specifier=str(req.specifier),extras=sorted(req.extras),marker=str(req.marker or '')))
        except Exception:
            rows.append(dict(raw=raw,state='unsupported-syntax',active=None))
            if re.match(r'(?i)^comfyui[-_]frontend[-_]package\b',line):frontend_problem=True
    version=pins[0] if pins and len(set(pins))==1 and not frontend_problem else None
    if not version:
        for row in rows:
            if row.get('state')=='frontend-static':row['state']='frontend-pin-unresolved'
    return dict(environment=env,requirements=rows,frontend_version=version,runtime_ready=False,executed=False)

def frontend_receipt(candidate,version):
    dest=candidate/'frontend481'
    if not dest.exists() and not dest.is_symlink():return None
    if dest.is_symlink() or not dest.is_dir():raise ValueError('invalid frontend directory')
    receipt=read_json(dest/'receipt.json',8*1024**2)
    if receipt.get('schema')!=1 or receipt.get('version')!=version or receipt.get('commit')!=candidate.name or receipt.get('executed') is not False or not HEX.fullmatch(str(receipt.get('wheel_sha256',''))) or receipt.get('files')!=inventory(dest/'static') or not plain(dest/'static/index.html'):raise ValueError('frontend cache mismatch; not overwritten')
    return dict(version=version,files=len(receipt['files']),wheel_sha256=receipt['wheel_sha256'],executed=False)

def plan(root,commit):
    source=prepare(root,commit);candidate=Path(root)/commit
    result=dependency_plan(source['requirements']);version=result['frontend_version']
    return dict(result,commit=commit,frontend=frontend_receipt(candidate,version) if version else None)

def install_frontend(root,commit,stage_name,filename,sha256,size):
    result=plan(root,commit);version=result['frontend_version'];candidate=Path(root)/commit
    if not version:raise ValueError('official frontend exact pin unavailable')
    if not isinstance(stage_name,str) or not re.fullmatch(r'\.frontend-download-[A-Za-z0-9_-]{1,64}',stage_name):raise ValueError('invalid download stage')
    stage=candidate/stage_name
    if stage.is_symlink() or not stage.is_dir():raise ValueError('invalid download directory')
    if not isinstance(filename,str) or not re.fullmatch(r'comfyui_frontend_package-[A-Za-z0-9.!+_]+-py3-none-any\.whl',filename) or Version(filename.split('-')[1])!=Version(version):raise ValueError('frontend wheel identity mismatch')
    wheel=stage/filename
    if not isinstance(sha256,str) or not HEX.fullmatch(sha256) or type(size) is not int or not 0<size<=WHEEL_LIMIT or not plain(wheel) or wheel.stat().st_size!=size or digest(wheel)!=sha256:raise ValueError('frontend wheel digest/size mismatch')
    if result['frontend'] is not None:
        if result['frontend']['wheel_sha256']!=sha256:raise ValueError('frontend wheel conflicts with existing cache')
        return dict(result['frontend'],reused=True,commit=commit)
    temp=Path(tempfile.mkdtemp(prefix='.frontend-verify-',dir=candidate));tree=temp/'static';tree.mkdir()
    try:
        with zipfile.ZipFile(wheel) as z:
            infos=z.infolist();seen={};explicit=set();total=0;metadata=[]
            if not infos or len(infos)>30000:raise ValueError('frontend wheel entry count')
            for info in infos:
                name=info.orig_filename;bits=parts(name);mode=stat.S_IFMT(info.external_attr>>16)
                if name!=info.filename or '\x00' in name or mode not in (0,stat.S_IFDIR,stat.S_IFREG) or (mode==stat.S_IFDIR and not info.is_dir()) or (mode==stat.S_IFREG and info.is_dir()) or info.flag_bits&1 or info.compress_type not in (zipfile.ZIP_STORED,zipfile.ZIP_DEFLATED):raise ValueError('invalid wheel member')
                for i in range(1,len(bits)+1):
                    path='/'.join(bits[:i]);key=unicodedata.normalize('NFC',path).casefold();kind='dir' if i<len(bits) or info.is_dir() else 'file'
                    if key in seen and seen[key]!=(path,kind):raise ValueError('wheel path collision')
                    seen[key]=(path,kind)
                path='/'.join(bits)
                if path in explicit:raise ValueError('duplicate wheel path')
                explicit.add(path)
                if info.is_dir() and info.file_size:raise ValueError('directory payload')
                if len(bits)==2 and bits[0].endswith('.dist-info') and bits[1]=='METADATA' and not info.is_dir():metadata.append(info)
                if not name.startswith(PREFIX) or len(bits)<3:continue
                p=tree.joinpath(*bits[2:]);
                if info.is_dir():p.mkdir(parents=True,exist_ok=True);continue
                total+=info.file_size
                if info.file_size>256*1024**2 or total>STATIC_LIMIT:raise ValueError('frontend expansion limit')
                p.parent.mkdir(parents=True,exist_ok=True);count=0
                with z.open(info) as src,p.open('xb') as out:
                    for chunk in iter(lambda:src.read(1024*1024),b''):
                        count+=len(chunk)
                        if count>info.file_size:raise ValueError('wheel length mismatch')
                        out.write(chunk)
                if count!=info.file_size:raise ValueError('wheel length mismatch')
            if len(metadata)!=1 or metadata[0].file_size>128*1024:raise ValueError('frontend metadata missing')
            meta=BytesParser().parsebytes(z.read(metadata[0]))
            if canonicalize_name(meta.get('Name',''))!=FRONT or Version(meta.get('Version',''))!=Version(version):raise ValueError('frontend metadata identity mismatch')
            py=meta.get('Requires-Python')
            if py and not SpecifierSet(py).contains(default_environment()['python_full_version'],prereleases=True):raise ValueError('frontend Python requirement mismatch')
        if not plain(tree/'index.html') or (tree/'index.html').stat().st_size==0:raise ValueError('frontend index missing')
        files=inventory(tree)
        if digest(wheel)!=sha256:raise ValueError('wheel changed during staging')
        (temp/'receipt.json').write_text(json.dumps(dict(schema=1,commit=commit,version=version,wheel_sha256=sha256,files=files,executed=False)),encoding='utf8')
        dest=candidate/'frontend481'
        if dest.exists() or dest.is_symlink():raise ValueError('frontend destination appeared')
        temp.rename(dest)
        return dict(frontend_receipt(candidate,version),reused=False,commit=commit)
    finally:
        if temp.exists():shutil.rmtree(temp)

def serve_manifest482(root,commit):
    # No arbitrary directories; recheck both immutable source and frontend receipts.
    result=plan(root,commit)
    if result['frontend'] is None:raise ValueError('verified official frontend unavailable')
    dest=Path(root)/commit/'frontend481'
    receipt=read_json(dest/'receipt.json',8*1024**2)
    files=receipt['files']
    for name,hashvalue in files.items():
        parts(name)
        if not HEX.fullmatch(hashvalue):raise ValueError('invalid frontend file identity')
    return dict(commit=commit,version=result['frontend_version'],wheel_sha256=receipt['wheel_sha256'],assets=files,executed=False,runtime_ready=False)

def frontend_dispatch(req,root):
    op=req['op'];commit=req['commit']
    if op=='comfy_frontend_serve482':return serve_manifest482(root,commit)
    if op=='comfy_frontend_plan481':return plan(root,commit)
    if op=='comfy_frontend_stage481':return install_frontend(root,commit,req['stage'],req['filename'],req['sha256'],req['size'])
    raise ValueError('unsupported frontend operation')

def dispatch(raw):
    try:
        req=json.loads(raw)
        return json.dumps(dict(ok=True,recipe=frontend_dispatch(req,req['root'])),ensure_ascii=False)
    except Exception as e:return json.dumps(dict(ok=False,error=str(e)[:1000]),ensure_ascii=False)
