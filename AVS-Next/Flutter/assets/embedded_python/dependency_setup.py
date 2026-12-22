"""Port of StudioLockedWheelE11c DiscoverAsync/AcquireAsync and Android _stage.
Pure-wheel metadata, verified wheel bundles, and explicitly approved per-job execution.
The existing resolver and wheel checker are copied unchanged from Avalonia.
"""
import hashlib,json,re,ssl,urllib.request,urllib.parse,os,tempfile,time,sys,zipfile,contextlib
from pathlib import Path
from avs_dependencies_e11c import discover,parse_requirements,validate
from avs_graph_e11c4c import _normalize,_wheel_check

TARGET='desktop-py3'
MAX_WHEEL=600000
class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,*args,**kwargs):return None

def fetch(url,limit):
    u=urllib.parse.urlsplit(url)
    if u.scheme!='https' or u.netloc not in ('pypi.org','files.pythonhosted.org') or u.query or u.fragment:raise ValueError('unapproved package URL')
    if not u.path.startswith('/pypi/' if u.netloc=='pypi.org' else '/packages/'):raise ValueError('unapproved package path')
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),NoRedirect(),urllib.request.HTTPSHandler(context=ssl.create_default_context()))
    deadline=time.monotonic()+90
    with opener.open(urllib.request.Request(url,headers={'User-Agent':'ArticleVideoStudio/0.1'}),timeout=20) as r:
        if r.status!=200:raise ValueError('PyPI HTTP failure')
        declared=r.headers.get('Content-Length')
        if declared is not None and not 0<=int(declared)<=limit:raise ValueError('response size limit')
        buf=bytearray()
        while True:
            if time.monotonic()>deadline:raise TimeoutError('package download timeout')
            b=r.read(min(32768,limit+1-len(buf)))
            if not b:break
            buf.extend(b)
            if len(buf)>limit:raise ValueError('response size limit')
        if declared is not None and len(buf)!=int(declared):raise ValueError('response length mismatch')
        return bytes(buf)

def release(name,version=None):
    if not re.fullmatch(r'[a-z0-9][a-z0-9-]{0,79}',name) or version is not None and not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9.!+_-]{0,63}',version):raise ValueError('invalid package identity')
    url='https://pypi.org/pypi/'+name+('/'+urllib.parse.quote(version,safe='') if version else '')+'/json'
    r=json.loads(fetch(url,4*1024*1024))
    if _normalize(r['info']['name'])!=name or version is not None and r['info']['version']!=version:raise ValueError('PyPI identity mismatch')
    return r

def eligible(f):
    return f.get('packagetype')=='bdist_wheel' and f.get('yanked') is False and isinstance(f.get('filename'),str) and f['filename'].endswith('-none-any.whl') and type(f.get('size')) is int and 1<=f['size']<=MAX_WHEEL

def lock_entries(lock):
    if not isinstance(lock,dict) or type(lock.get('schema')) is not int or lock['schema']!=1 or lock.get('target')!=TARGET or not isinstance(lock.get('packages'),list) or not 1<=len(lock['packages'])<=32:raise ValueError('invalid desktop lock')
    entries={}
    for p in lock['packages']:
        if not isinstance(p,dict) or set(p)!={'name','version','filename','sha256'}:raise ValueError('invalid lock entry')
        n=_normalize(p['name']);v=p['version'];f=p['filename'];h=p['sha256']
        if n!=p['name'] or n in entries or not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9.!+_-]{0,63}',v) or not re.fullmatch(r'[A-Za-z0-9_.+!-]{1,200}\.whl',f) or not re.fullmatch(r'[a-f0-9]{64}',h):raise ValueError('invalid package identity')
        parts=f[:-4].split('-')
        if len(parts) not in (5,6) or _normalize(parts[0])!=n or parts[1]!=v or parts[-2:]!=['none','any'] or 'py3' not in parts[-3].split('.'):raise ValueError('incompatible wheel')
        if n in ('numpy','torch'):raise ValueError('tensor runtime must be installed separately')
        entries[n]=dict(p,pure_candidate=True)
    return entries

def external_requirements(requirements,external_versions):
    # Keep the old resolver unchanged. The approved native runtime satisfies
    # only active, matching PEP 508 constraints; never fetch a substitute wheel.
    from _avs_packaging_e11c.requirements import Requirement
    from _avs_packaging_e11c.markers import default_environment
    from _avs_packaging_e11c.version import Version
    env=default_environment();env['extra']='';result=[]
    for raw in requirements:
        req=Requirement(raw);name=_normalize(req.name)
        if req.marker and not req.marker.evaluate(environment=env):continue
        if name in external_versions:
            if req.url or req.extras or not req.specifier.contains(Version(external_versions[name]),prereleases=True):raise ValueError('native dependency version mismatch: '+raw)
        else:result.append(raw)
    return result

def discover_online(roots,external_versions=None):
    external_versions=external_versions or {}
    if external_versions:roots=external_requirements(roots,external_versions)
    catalog={};releases={}
    for step in range(65):
        result=discover(roots,catalog,releases,TARGET)
        if result['state']=='draft':lock_entries(result['lock']);return result['lock']
        if step==64:raise ValueError('dependency search limit')
        name,version=result['name'],result['version'];r=release(name,version)
        if version is None:
            versions=[v for v,fs in r['releases'].items() if any(eligible(f) for f in fs)]
            if len(versions)>4096 or name in catalog:raise ValueError('catalog limit')
            catalog[name]=versions
        else:
            info=r['info'];deps=info.get('requires_dist') or [];files=[dict(filename=f['filename'],sha256=f['digests']['sha256'],size=f['size'],yanked=f['yanked'],requires_python=f.get('requires_python')) for f in r['urls'] if eligible(f)]
            if len(deps)>32 or any(not isinstance(d,str) or len(d)>300 for d in deps) or len(files)>128 or name+'=='+version in releases:raise ValueError('release metadata limit')
            if external_versions:
                try:deps=external_requirements(deps,external_versions)
                except ValueError:files=[] # allow legacy resolver to backtrack
            releases[name+'=='+version]=dict(files=files,requires_dist=deps,requires_python=info.get('requires_python'))
    raise ValueError('dependency search exhausted')

def read_cached(p,root):
    path=root/(p['sha256']+'.whl')
    if path.is_symlink() or not path.is_file() or not 1<=path.stat().st_size<=MAX_WHEEL:return None
    data=path.read_bytes()
    if hashlib.sha256(data).hexdigest()!=p['sha256']:return None
    return data

def atomic_write(path,data):
    fd,tmp=tempfile.mkstemp(dir=path.parent,prefix='.wheel-')
    try:
        with os.fdopen(fd,'wb') as f:f.write(data);f.flush();os.fsync(f.fileno())
        os.replace(tmp,path)
    finally:
        if os.path.exists(tmp):os.unlink(tmp)

def check_bundle(lock,root,external_versions=None, reserved=(), extras477=None):
    external_versions=external_versions or {}
    if 'requested_extras477' in lock and extras477 is None:raise ValueError('requested extras require verified torch auto lock')
    entries=lock_entries(lock);infos={};owners={}
    for name,p in entries.items():
        data=read_cached(p,root)
        if data is None:raise ValueError('missing or altered wheel: '+name)
        infos[name]=_wheel_check(p,data)
        if extras477 is not None:
            from torch_extensions475 import pure_metadata477
            infos[name]=pure_metadata477(root/(p['sha256']+'.whl'),infos[name])
        # Same namespace collision policy as legacy execute_custom, without imports.
        with zipfile.ZipFile(root/(p['sha256']+'.whl')) as z:
            for item in z.namelist():
                top=item.split('/')[0];top=top.removesuffix('.py') if '/' not in item else top
                if not re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]*',top):continue
                if top in reserved or top.casefold() in reserved or top in external_versions or top in sys.stdlib_module_names or top in sys.modules or top.startswith('_avs_') or top in ('avs_dependencies_e11c','avs_graph_e11c4c','dependency_setup','native_numpy','native_torch'):raise ValueError('wheel shadows runtime: '+top)
                if top in owners and owners[top]!=name:raise ValueError('wheel namespace collision: '+top)
                owners[top]=name
    if extras477 is not None:
        from torch_extensions475 import validate477
        verified=validate477(entries,infos,external_versions,extras477)
    else:verified=validate(entries,infos,external_versions=external_versions)
    return dict(ok=True,**verified,cached=True,execution_verified=False)

def acquire(lock,root,external_versions=None,reserved=(),extras477=None):
    entries=lock_entries(lock);root.mkdir(parents=True,exist_ok=True)
    if root.is_symlink():raise ValueError('invalid cache directory')
    for p in entries.values():
        if read_cached(p,root) is not None:continue
        r=release(p['name'],p['version']);fs=[f for f in r['urls'] if eligible(f) and f['filename']==p['filename'] and f['digests']['sha256'].lower()==p['sha256']]
        if len(fs)!=1:raise ValueError('fixed wheel unavailable')
        f=fs[0];u=urllib.parse.urlsplit(f['url'])
        if u.scheme!='https' or u.netloc!='files.pythonhosted.org' or not u.path.startswith('/packages/') or urllib.parse.unquote(u.path.rsplit('/',1)[-1])!=p['filename'] or u.query or u.fragment:raise ValueError('wheel URL mismatch')
        data=fetch(f['url'],MAX_WHEEL)
        if len(data)!=f['size']:raise ValueError('wheel size mismatch')
        _wheel_check(p,data)
        dst=root/(p['sha256']+'.whl')
        if not dst.exists() and len(list(root.glob('*.whl')))>=64:raise ValueError('wheel cache full')
        atomic_write(dst,data)
    result=check_bundle(lock,root,external_versions,reserved,extras477)
    # Publish the validated lock only after the entire dependency closure passes.
    atomic_write(root/'lock.json',json.dumps(lock,sort_keys=True).encode())
    return result

def verified_lock(root):
    lockfile=root/'lock.json'
    if root.is_symlink() or lockfile.is_symlink() or not lockfile.is_file() or lockfile.stat().st_size>100000:raise ValueError('no verified wheel bundle')
    return json.loads(lockfile.read_bytes())

def execution(req,root):
    # Reuse the Avalonia evaluator and custom-node runtime as-is. A fresh
    # interpreter per job is lifecycle isolation, NOT a security sandbox.
    from avs_graph_e11c4c import builtin_outputs,execute_custom,builtin_pixel_dag
    op=req['op']
    if op=='builtin':
        return dict(ok=True,executed=True,outputs=builtin_outputs(req['workflow']))
    if op=='pixel_graph':
        if set(req)!={'op','workflow','images'}:raise ValueError('unexpected pixel graph fields')
        return dict(ok=True,executed=True,outputs=builtin_pixel_dag(req['workflow'],req['images']))
    if op not in ('custom_plan','custom_execute','import_plan','import_check'):raise ValueError('unsupported execution operation')
    lock=verified_lock(root);entries=lock_entries(lock)
    if op in ('custom_execute','import_check') and (req.get('approved') is not True or req.get('lock')!=lock):raise ValueError('explicit approval of current wheel lock required')
    # Copy the verified bytes into a job-owned temporary directory, then
    # revalidate this snapshot before importing. No mutable cache is on sys.path.
    with tempfile.TemporaryDirectory(prefix='avs-wheel-job-') as tmp:
        snapshot=Path(tmp)
        for p in entries.values():
            data=read_cached(p,root)
            if data is None:raise ValueError('missing or altered wheel: '+p['name'])
            (snapshot/(p['sha256']+'.whl')).write_bytes(data)
        check_bundle(lock,snapshot)
        if op.startswith('custom_'):
            with contextlib.redirect_stdout(sys.stderr):
                result=execute_custom(dict(req,op=op),snapshot,entries)
            return dict(result,lock=lock)
        return import_snapshot(dict(req,tensor_catalog466=False,audio_catalog470=False),snapshot,entries,lock)

def catalog466(imported, tensor=False,audio=False):
    """Approved schema inspection only: never instantiate or run a node."""
    import math
    from avs_graph_e11c4c import CUSTOM_STANDARD450,AUDIO_HANDLES472,combo473
    kinds={'INT','FLOAT','STRING','BOOLEAN'}|({'IMAGE'} if tensor else set())|({'AUDIO'}|AUDIO_HANDLES472 if audio and tensor else set())
    mapping=getattr(imported,'NODE_CLASS_MAPPINGS',None)
    if not isinstance(mapping,dict) or len(mapping)>128:raise ValueError('invalid or oversized NODE_CLASS_MAPPINGS')
    nodes=[]; skipped=0; catalog_bytes473=0
    for name,cls in mapping.items():
        try:
            if not isinstance(name,str) or not 1<=len(name)<=128 or name in CUSTOM_STANDARD450 or name in ('EmptyImage','ImageInvert','SaveImage','SaveAudio','CheckpointLoaderSimple','CLIPTextEncode','EmptyLatentImage','KSampler','VAEDecode'):raise ValueError()
            fn=getattr(cls,'FUNCTION',None);out=getattr(cls,'RETURN_TYPES',None)
            if not isinstance(fn,str) or not re.fullmatch(r'[A-Za-z][A-Za-z0-9_]*',fn) or not isinstance(out,tuple) or not 1<=len(out)<=8 or any(not isinstance(k,str) or k not in kinds for k in out):raise ValueError()
            schema=cls.INPUT_TYPES()
            if not isinstance(schema,dict) or set(schema)-{'required','optional'}:raise ValueError()
            required=schema.get('required',{});optional=schema.get('optional',{})
            if not isinstance(required,dict) or not isinstance(optional,dict) or set(required)&set(optional) or len(required)+len(optional)>32:raise ValueError()
            inputs=[]
            for group,fields in [('required',required),('optional',optional)]:
                for key,spec in fields.items():
                    if not isinstance(key,str) or not re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]{0,63}',key) or not isinstance(spec,tuple) or not 1<=len(spec)<=2 or (not isinstance(spec[0],(list,tuple)) and (not isinstance(spec[0],str) or spec[0] not in kinds)):raise ValueError()
                    if isinstance(spec[0],(list,tuple)):
                        choices,default,_=combo473(spec)
                        inputs.append(dict(name=key,kind='STRING',required=group=='required',default=default,choices473=choices))
                        continue
                    kind=spec[0];options=spec[1] if len(spec)==2 else {}
                    if not isinstance(options,dict):raise ValueError()
                    default=None if kind in AUDIO_HANDLES472 else options.get('default',{'INT':0,'FLOAT':0.0,'STRING':'','BOOLEAN':False,'IMAGE':None,'AUDIO':None}[kind])
                    if kind in ('IMAGE','AUDIO') or kind in AUDIO_HANDLES472:default=None
                    elif kind=='INT' and (type(default) is not int or abs(default)>2**53):raise ValueError()
                    elif kind=='FLOAT' and (type(default) not in (int,float) or abs(default)>2**53 or not math.isfinite(default)):raise ValueError()
                    elif kind=='STRING' and (type(default) is not str or len(default)>4096):raise ValueError()
                    elif kind=='BOOLEAN' and type(default) is not bool:raise ValueError()
                    field=dict(name=key,kind=kind,required=group=='required',default=default)
                    if kind=='STRING' and options.get('multiline') is True:field['multiline473']=True
                    inputs.append(field)
            node=dict(name=name,inputs=inputs,outputs=list(out))
            size=len(json.dumps(node,ensure_ascii=False).encode('utf8'))
            if size>65536 or catalog_bytes473+size>524288:raise ValueError('catalog size limit')
            nodes.append(node);catalog_bytes473+=size
        except Exception:
            skipped+=1
    return dict(nodes=nodes,skipped=skipped)

def import_snapshot(req,snapshot,entries,lock,probe=None):
    op=req['op']
    import importlib,zipimport
    module=req.get('module')
    if not isinstance(module,str) or not re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]{0,79}',module):raise ValueError('invalid module name')
    wheels=[str(snapshot/(p['sha256']+'.whl')) for p in entries.values()]
    origins=[w for w in wheels if zipimport.zipimporter(w).find_spec(module) is not None]
    if len(origins)!=1 or module in sys.modules or module in sys.stdlib_module_names:raise ValueError('module must belong to exactly one verified wheel')
    if op=='import_plan':return dict(ok=True,lock=lock,module=module,executed=False)
    old=sys.path[:];before=set(sys.modules)
    try:
        sys.path[:0]=wheels;importlib.invalidate_caches()
        with contextlib.redirect_stdout(sys.stderr):
            imported=importlib.import_module(module)
        if not str(getattr(imported,'__file__','')).startswith(origins[0]+os.sep):raise ValueError('import origin mismatch')
        result=dict(ok=True,module=module,executed=True,execution_verified=True)
        if req.get('catalog466') is True:
            with contextlib.redirect_stdout(sys.stderr):result['catalog466']=catalog466(imported,req.get('tensor_catalog466') is True,req.get('audio_catalog470') is True)
        if probe is not None:result['probe']=probe(imported)
        return result
    finally:
        sys.path[:]=old
        for name in set(sys.modules)-before:
            filename=str(getattr(sys.modules.get(name),'__file__',''))
            if any(filename.startswith(w+os.sep) for w in wheels):sys.modules.pop(name,None)
        importlib.invalidate_caches()


def numpy_custom(req,base):
    """Independent pure-wheel bundle bound to the exact verified NumPy receipt.
    Plan without importing third-party code; execute a fresh verified snapshot.
    """
    from native_numpy import record,cached,run_numpy
    from avs_dependencies_e11c import ImageTensorE11c4b
    from avs_graph_e11c4c import execute_custom,_graph,CUSTOM_STANDARD450
    numpy_root=base/'native-numpy-v1';descriptor=record(numpy_root)
    if req.get('descriptor')!=descriptor:raise ValueError('NumPy receipt changed; plan again')
    external={'numpy':descriptor['version']}
    parent=base/'numpy-wheel-cache-v1';root=parent/descriptor['sha256']
    if parent.is_symlink() or root.is_symlink():raise ValueError('invalid NumPy dependency cache')
    op=req['op']
    if op=='numpy_wheels_plan':
        roots=parse_requirements(req['requirements'])['roots']
        return dict(ok=True,lock=discover_online(roots,external),descriptor=descriptor,executed=False)
    if op=='numpy_wheels_acquire':return dict(acquire(req['lock'],root,external),descriptor=descriptor)
    lock=verified_lock(root)
    if op=='numpy_wheels_verify':return dict(check_bundle(lock,root,external),lock=lock,descriptor=descriptor)
    if op not in ('numpy_custom_plan','numpy_custom_execute','numpy_import_plan','numpy_import_check'):raise ValueError('unsupported NumPy custom operation')
    if op.startswith('numpy_custom_'):
        nodes,_,_=_graph(req['workflow'])
        mixed=any(n['class_type'] in CUSTOM_STANDARD450 for n in nodes.values())
        if not 1<=sum(n['class_type']=='SaveImage' for n in nodes.values())<=(4 if mixed else 1):raise ValueError('invalid SaveImage count')
    if op in ('numpy_custom_execute','numpy_import_check') and (req.get('approved') is not True or req.get('lock')!=lock):raise ValueError('explicit approval of current NumPy and wheel lock required')
    entries=lock_entries(lock)
    with tempfile.TemporaryDirectory(prefix='avs-numpy-wheel-job-') as tmp:
        snapshot=Path(tmp)
        for item in entries.values():
            data=read_cached(item,root)
            if data is None:raise ValueError('missing or altered wheel: '+item['name'])
            (snapshot/(item['sha256']+'.whl')).write_bytes(data)
        check_bundle(lock,snapshot,external)
        if op=='numpy_custom_plan':
            result=execute_custom(dict(req,op='custom_plan'),snapshot,entries,plan_versions=external)
        elif op=='numpy_import_plan':
            result=import_snapshot(dict(req,op='import_plan'),snapshot,entries,lock)
        else:
            def execute(np):
                if op=='numpy_import_check':return import_snapshot(dict(req,op='import_check',tensor_catalog466=True,audio_catalog470=False),snapshot,entries,lock)
                return execute_custom(dict(req,op='custom_execute'),snapshot,entries,tensor=ImageTensorE11c4b(np,'numpy'))
            result=run_numpy(descriptor,cached(numpy_root,descriptor),custom=execute)
        return dict(result,descriptor=descriptor,lock=lock,pytorch_verified=False)

def torch_custom(req,base):
    """Independent pure-wheel bundle bound to the exact verified PyTorch lock.
    Plan without importing third-party code; execute a fresh verified snapshot.
    """
    from native_torch import record,execute,ROOTS,abi,DeviceImageTensor
    from avs_dependencies_e11c import ImageTensorE11c4b
    from avs_graph_e11c4c import execute_custom,_graph,CUSTOM_STANDARD450,audio_graph470
    torch_root=base/'native-torch-v1';descriptor=record(torch_root)
    if req.get('descriptor')!=descriptor:raise ValueError('PyTorch receipt changed; plan again')
    external={'torch':next(p['version'] for p in descriptor['packages'] if p['name']=='torch')}
    reserved={name.removesuffix('.py') for names in ROOTS.values() for name in names}
    parent=base/'torch-wheel-cache-v1';root=parent/hashlib.sha256(json.dumps(descriptor,sort_keys=True,separators=(',',':')).encode()).hexdigest()
    if parent.is_symlink() or root.is_symlink():raise ValueError('invalid PyTorch dependency cache')
    op=req['op']
    import torch_extensions475 as ext475
    base_versions475={p['name']:p['version'] for p in descriptor['packages']}
    external.update(base_versions475)
    cache475=root/'extensions475'
    def extras_for477(lock):
        if 'requested_extras477' not in lock:return None
        allowed=set(lock_entries(lock))
        if 'extensions475' in lock:allowed.update(ext475.entries(lock['extensions475']))
        return ext475.extras_map477(lock['requested_extras477'],allowed)
    if op=='torch_wheels_update_plan':
        previous=verified_lock(root)
        text=previous.get('requirements478')
        if not isinstance(text,str):raise ValueError('no saved requirements; install once with 00.478 or later')
        result=torch_custom(dict(req,op='torch_wheels_plan',requirements=text),base)
        return dict(result,unchanged478=result['lock']==previous)
    if op=='torch_wheels_plan':
        auto476=ext475.auto_requirements476(req['requirements'])
        if auto476 is not None:
            lock=ext475.auto_plan476(*auto476,release,base_versions475)
            lock_entries(lock)
            lock['requirements478']='\n'.join(auto476[0])+ '\n[extensions-auto]\n'+'\n'.join(auto476[1])
            return dict(ok=True,lock=lock,descriptor=descriptor,executed=False)
        pure475,extensions475=ext475.split_requirements(req['requirements'])
        roots=parse_requirements(pure475)['roots']
        if extensions475 is None:return dict(ok=True,lock=dict(discover_online(roots,external),requirements478='\n'.join(roots)),descriptor=descriptor,executed=False)
        extra475=ext475.plan(extensions475,release,base_versions475)
        external.update(base_versions475);external.update({p['name']:p['version'] for p in extra475['packages']})
        lock=discover_online(roots,external);lock['extensions475']=extra475;lock['requirements478']='\n'.join(roots)+'\n[extensions]\n'+'\n'.join(n+'=='+v for n,v in sorted(ext475.pins(extensions475).items()))
        return dict(ok=True,lock=lock,descriptor=descriptor,executed=False)
    if op=='torch_wheels_acquire':
        lock=req['lock'];extra475=lock.get('extensions475');extras477=extras_for477(lock)
        if 'previous478' in req and req['previous478']!=verified_lock(root):raise ValueError('dependency lock changed; update again')
        if len(json.dumps(lock,sort_keys=True).encode())>100000:raise ValueError('dependency lock exceeds verification limit')
        if extra475 is not None:
            if set(lock_entries(lock)) & set(ext475.entries(extra475)):raise ValueError('duplicate pure/extension package')
            for item in ext475.entries(extra475).values():ext475.acquire(item,cache475)
            versions475,owners475=ext475.inspect(extra475,cache475,base_versions475,reserved,extras477=extras477)
            external.update(base_versions475);external.update(versions475);reserved.update(owners475)
        return dict(acquire(lock,root,external,reserved,extras477),descriptor=descriptor)
    lock=verified_lock(root)
    extra475=lock.get('extensions475');extras477=extras_for477(lock)
    if extra475 is not None:
        if set(lock_entries(lock)) & set(ext475.entries(extra475)):raise ValueError('duplicate pure/extension package')
        versions475,owners475=ext475.inspect(extra475,cache475,base_versions475,reserved,extras477=extras477)
        external.update(base_versions475);external.update(versions475);reserved.update(owners475)
    if op=='torch_wheels_verify':return dict(check_bundle(lock,root,external,reserved,extras477),lock=lock,descriptor=descriptor)
    if op not in ('torch_custom_plan','torch_custom_execute','torch_import_plan','torch_import_check'):raise ValueError('unsupported PyTorch custom operation')
    device453=req.get('device','cpu')
    if device453 not in ('cpu','mps') or (device453=='mps' and (not op.startswith('torch_custom_') or not abi().startswith('osx-arm64-'))):raise ValueError('unsupported custom PyTorch device; Metal requires Apple Silicon')
    if op.startswith('torch_custom_'):
        nodes,edges,_=_graph(req['workflow']);audio470=audio_graph470(nodes,edges)
        mixed=any(n['class_type'] in CUSTOM_STANDARD450 for n in nodes.values())
        if device453=='mps' and not (mixed or audio470):raise ValueError('Metal requires mixed IMAGE or AUDIO graph')
        if not audio470 and not 1<=sum(n['class_type']=='SaveImage' for n in nodes.values())<=(4 if mixed else 1):raise ValueError('invalid SaveImage count')
    if op in ('torch_custom_execute','torch_import_check') and (req.get('approved') is not True or req.get('lock')!=lock):raise ValueError('explicit approval of current PyTorch and wheel lock required')
    entries=lock_entries(lock)
    with tempfile.TemporaryDirectory(prefix='avs-torch-wheel-job-') as tmp:
        snapshot=Path(tmp)
        site475=None
        if extra475 is not None and op in ('torch_custom_execute','torch_import_check'):
            site475=Path.cwd()/'avs-extension475';site475.mkdir()
            ext475.inspect(extra475,cache475,base_versions475,{name.removesuffix('.py') for names in ROOTS.values() for name in names},site475,extras477=extras477)
        for item in entries.values():
            data=read_cached(item,root)
            if data is None:raise ValueError('missing or altered wheel: '+item['name'])
            (snapshot/(item['sha256']+'.whl')).write_bytes(data)
        check_bundle(lock,snapshot,external,reserved,extras477)
        if op=='torch_custom_plan':
            result=execute_custom(dict(req,op='custom_plan'),snapshot,entries,plan_versions=external,extras477=extras477)
        elif op=='torch_import_plan':
            result=import_snapshot(dict(req,op='import_plan'),snapshot,entries,lock)
        else:
            def custom(torch):
                if op=='torch_import_check':return import_snapshot(dict(req,op='import_check',tensor_catalog466=True,audio_catalog470=True),snapshot,entries,lock)
                tensor475=DeviceImageTensor(torch,'mps') if device453=='mps' else ImageTensorE11c4b(torch,'torch')
                if extra475 is not None or len(external)>1 or extras477 is not None:return execute_custom(dict(req,op='custom_execute'),snapshot,entries,tensor=tensor475,runtime_versions475=external,extras477=extras477)
                return execute_custom(dict(req,op='custom_execute'),snapshot,entries,tensor=tensor475)
            import importlib
            old475=sys.path[:]
            try:
                # NumPy etc. may be imported during torch initialization. Make the
                # verified additions available BEFORE the fixed torch site is loaded.
                if site475 is not None:sys.path.insert(0,str(site475));importlib.invalidate_caches()
                result=execute(torch_root/'installed'/'site',custom=custom,device='mps',allow_audio_custom_mps474=True) if device453=='mps' and audio470 else execute(torch_root/'installed'/'site',custom=custom,device='mps',allow_mixed_custom_mps453=True) if device453=='mps' else execute(torch_root/'installed'/'site',custom=custom)
            finally:sys.path[:]=old475;importlib.invalidate_caches()
        return dict(result,descriptor=descriptor,lock=lock,pytorch_verified=op in ('torch_custom_execute','torch_import_check'))

def dispatch(request):
    try:
        req=json.loads(request);root=Path(sys.path[0]).parent.parent.parent/'pure-wheel-cache-v1'
        op=req['op']
        if 'torch_profile527' in req:
            if not (op.startswith(('comfy_dependencies_','comfy_registry_')) or op=='comfy_backend_start483' or op in ('torch_status','torch_plan','torch_install','torch_probe_pending','torch_commit_pending')):raise ValueError('GPU profile not supported for operation')
            from native_torch import configure527
            configure527(req['torch_profile527'])
        if op=='comfy_backend_start483':
            from comfy_backend483 import launch
            launch(root.parent.parent/'comfy-upstream-v1',root.parent,req)
            raise RuntimeError('backend exited')
        elif op in ('comfy_dependencies_status484','comfy_dependencies_stage484'):
            from comfy_dependencies484 import status,stage
            action=status if op=='comfy_dependencies_status484' else stage
            result=dict(action(root.parent.parent/'comfy-upstream-v1',root.parent,req),ok=True)
        elif op.startswith('comfy_registry_'):
            from comfy_registry485 import dispatch as registry_dispatch
            result=dict(registry_dispatch(root.parent.parent/'comfy-upstream-v1',root.parent,req),ok=True)
        elif op=='comfy_source_prepare480':
            from comfy_source480 import prepare
            result=dict(prepare(root.parent.parent/'comfy-upstream-v1',req['commit']),ok=True)
        elif op in ('comfy_frontend_plan481','comfy_frontend_stage481','comfy_frontend_serve482'):
            from comfy_frontend481 import frontend_dispatch
            result=dict(frontend_dispatch(req,root.parent.parent/'comfy-upstream-v1'),ok=True)
        elif op.startswith('comfy_models_'):
            from comfy_models478 import dispatch as model_dispatch
            result=model_dispatch(req,root.parent/'comfy-models-v1'/'models')
        elif op.startswith(('numpy_wheels_','numpy_custom_','numpy_import_')):
            result=numpy_custom(req,root.parent)
        elif op.startswith(('torch_wheels_','torch_custom_','torch_import_')):
            result=torch_custom(req,root.parent)
        elif op.startswith('torch_'):
            from native_torch import dispatch as torch_dispatch,torch_path527
            result=torch_dispatch(req,torch_path527(root.parent),release)
        elif op.startswith('numpy_'):
            from native_numpy import dispatch as numpy_dispatch
            result=numpy_dispatch(req,root.parent/'native-numpy-v1',release,fetch,atomic_write)
        elif op=='plan':
            roots=parse_requirements(req['requirements'])['roots']
            result={'ok':True,'lock':discover_online(roots),'executed':False}
        elif op=='acquire':result=acquire(req['lock'],root)
        elif op=='verify':
            lock=verified_lock(root);result=dict(check_bundle(lock,root),lock=lock)
        elif op in ('builtin','pixel_graph','custom_plan','custom_execute','import_plan','import_check'):result=execution(req,root)
        else:raise ValueError('unsupported dependency operation')
        return json.dumps(result,ensure_ascii=False)
    except Exception as exc:return json.dumps({'ok':False,'error':str(exc)[:2000]},ensure_ascii=False)
