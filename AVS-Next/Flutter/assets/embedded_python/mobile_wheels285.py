"""Mobile data-only wheel preparation. App supplies HTTPS transport and cache root.
Appended to the existing dependency_setup.py in the trusted embedded bridge.
Generic wheels remain data-only. Android fixed-probe operations below admit only
release-pinned pure wheels after explicit approval; no arbitrary code execution.
"""
import base64
TARGET='mobile-py3'

def mobile_metadata(raw,name,version):
    if not re.fullmatch(r'[a-z0-9][a-z0-9-]{0,79}',name) or version is not None and not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9.!+_-]{0,63}',version):raise ValueError('invalid package identity')
    r=json.loads(raw);info=r['info']
    if _normalize(info['name'])!=name or version is not None and info['version']!=version:raise ValueError('PyPI identity mismatch')
    if version is None:
        versions=[v for v,fs in r['releases'].items() if any(eligible(f) for f in fs)]
        if len(versions)>4096:raise ValueError('catalog limit')
        return {'versions':versions}
    deps=info.get('requires_dist') or []
    files=[dict(filename=f['filename'],sha256=f['digests']['sha256'].lower(),size=f['size'],yanked=f['yanked'],requires_python=f.get('requires_python')) for f in r['urls'] if eligible(f)]
    if len(deps)>32 or any(not isinstance(d,str) or len(d)>300 for d in deps) or len(files)>128:raise ValueError('release metadata limit')
    return {'release':dict(files=files,requires_dist=deps,requires_python=info.get('requires_python'))}

def mobile_root(raw):
    p=Path(raw)
    if not p.is_absolute() or p.name!='mobile-wheel-cache285' or p.is_symlink() or any(x.is_symlink() for x in p.parents):raise ValueError('invalid mobile cache directory')
    # iOS /var is normally an alias for /private/var; caller supplies canonical path.
    p.mkdir(parents=True,exist_ok=True)
    return p

def mobile_file(raw,p):
    r=json.loads(raw)
    if _normalize(r['info']['name'])!=p['name'] or r['info']['version']!=p['version']:raise ValueError('PyPI identity mismatch')
    rows=[f for f in r['urls'] if eligible(f) and f['filename']==p['filename'] and f['digests']['sha256'].lower()==p['sha256']]
    if len(rows)!=1:raise ValueError('fixed wheel unavailable')
    f=rows[0];u=urllib.parse.urlsplit(f['url'])
    if u.scheme!='https' or u.netloc!='files.pythonhosted.org' or not u.path.startswith('/packages/') or urllib.parse.unquote(u.path.rsplit('/',1)[-1])!=p['filename'] or u.query or u.fragment:raise ValueError('wheel URL mismatch')
    return {'url':f['url'],'size':f['size']}

# Reuse desktop import_snapshot's exact-wheel origin gate without executing
# downloaded code. Compile source to code objects without running them, then discard.
# This is a compatibility preflight, not a security sandbox or import success.
def mobile_import_plan(root,module=None):
    import io,zipimport
    lock=verified_lock(root);entries=lock_entries(lock)
    with tempfile.TemporaryDirectory(prefix='.plan-',dir=root) as tmp:
        snapshot=Path(tmp)
        for p in entries.values():
            data=read_cached(p,root)
            if data is None:raise ValueError('missing or altered wheel: '+p['name'])
            (snapshot/(p['sha256']+'.whl')).write_bytes(data)
        check_bundle(lock,snapshot)
        modules={};count=0;size=0
        for name,p in entries.items():
            data=read_cached(p,snapshot)
            with zipfile.ZipFile(io.BytesIO(data)) as z:
                candidates=set()
                for f in z.infolist():
                    parts=f.filename.split('/')
                    top=parts[0]
                    if len(parts)==1 and top.endswith('.py'):candidates.add(top[:-3])
                    elif len(parts)==2 and parts[1]=='__init__.py':candidates.add(top)
                    # Never admit precompiled code to the syntax-preflight set.
                    if f.filename.lower().endswith(('.pyc','.pyo')):raise ValueError('precompiled wheel code not supported')
                    if module is None or not f.filename.endswith('.py') or not (top==module+'.py' or top==module):continue
                    count+=1;size+=f.file_size
                    if count>512 or size>8_000_000:raise ValueError('source syntax limit')
                    try:compile(z.read(f),f.filename,'exec',dont_inherit=True)
                    except (SyntaxError,ValueError,RecursionError) as e:raise ValueError('Python syntax incompatibility: '+f.filename) from e
                archive=str(snapshot/(p['sha256']+'.whl'))
                try:
                    importer=zipimport.zipimporter(archive)
                    for candidate in sorted(candidates):
                        if not re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]{0,79}',candidate) or candidate in sys.modules or candidate in sys.stdlib_module_names:continue
                        spec=importer.find_spec(candidate)
                        if spec is None or spec.origin is None:continue
                        if candidate in modules:raise ValueError('ambiguous module origin')
                        modules[candidate]=name
                finally:
                    # The persistent mobile interpreter must not accumulate deleted archives.
                    cache=getattr(zipimport,'_zip_directory_cache',None)
                    if isinstance(cache,dict):cache.pop(archive,None)
        if len(modules)>256:raise ValueError('module candidate limit')
        if module is not None:
            if not isinstance(module,str) or module not in modules or count<1:raise ValueError('module must belong to exactly one verified wheel')
        return {'lock':lock,'modules':[{'module':m,'package':n} for m,n in sorted(modules.items())],'module':module,'source_files':count,'source_bytes':size,'syntax_verified':module is not None,'execution_verified':False}

# Android only: allowlisted packages with release-pinned bytes and fixed function
# probes. Never treat a user-provided lock as an executable allowlist. The legacy
# wheel checker and desktop import_snapshot origin gate are reused unchanged in
# substance; the callback merely checks a fixed result before cleanup.
FIXED_PROBES310={
 'six':dict(name='six',version='1.17.0',filename='six-1.17.0-py2.py3-none-any.whl',sha256='4721f391ed90541fddacab5acf947aa0d3dc7d27b2e1e8eda2be8970586c3274'),
 'idna':dict(name='idna',version='3.17',filename='idna-3.17-py3-none-any.whl',sha256='466e48829084efe2548012b855df21540b96f2e20e51bd124c851536556a592c'),
}
def fixed_probe310(module, imported):
    if imported.__version__!=FIXED_PROBES310[module]['version']:raise ValueError('fixed probe version mismatch')
    if module=='six':
        if imported.ensure_text(b'AVS')!='AVS' or imported.ensure_binary('日本語')!='日本語'.encode('utf-8') or not imported.PY3:raise ValueError('six functional probe mismatch')
        return 'six UTF-8 roundtrip'
    if module=='idna':
        encoded=imported.encode('bücher.example')
        if encoded!=b'xn--bcher-kva.example' or imported.decode(encoded)!='bücher.example':raise ValueError('IDNA functional probe mismatch')
        return 'IDNA encode/decode roundtrip'
    raise ValueError('unsupported fixed probe')

def _fixed_android310():
    return sys.platform=='android'

def fixed_dispatch310(req):
    if not _fixed_android310():raise ValueError('downloaded code execution is Android-only')
    op=req['op'];module=req.get('module')
    if not isinstance(module,str) or module not in FIXED_PROBES310:raise ValueError('unsupported fixed probe module')
    fields={'fixed_plan':set(),'fixed_file':{'lock','approved','raw'},'fixed_stage':{'lock','approved','data'},'fixed_execute':{'lock','approved'}}
    if op not in fields or set(req)!=fields[op]|{'op','module','root'}:raise ValueError('unexpected fixed probe fields')
    p=FIXED_PROBES310[module];lock=dict(schema=1,target=TARGET,packages=[dict(p)])
    if op!='fixed_plan' and (req.get('approved') is not True or req.get('lock')!=lock):raise ValueError('explicit approval of fixed wheel required')
    # Do not replace the ordinary user dependency lock or allow caller-selected filenames.
    root=Path(req['root'])
    if root.parent.name!=module or root.parent.parent.name!='fixed-probes310':raise ValueError('fixed probe cache path mismatch')
    root=mobile_root(str(root))
    entry=lock_entries(lock)[module]
    if op=='fixed_plan':
        data=read_cached(entry,root)
        if data is not None:_wheel_check(entry,data)
        return dict(lock=lock,module=module,cached=data is not None,execution_verified=False,executed=False)
    if op=='fixed_file':return mobile_file(req['raw'],entry)
    if op=='fixed_stage':
        encoded=req['data']
        if not isinstance(encoded,str) or len(encoded)>800000:raise ValueError('wheel data limit')
        data=base64.b64decode(encoded,validate=True);_wheel_check(entry,data)
        dst=root/(entry['sha256']+'.whl')
        if dst.is_symlink():raise ValueError('wheel cache link')
        atomic_write(dst,data);return dict(cached=True)
    import zipimport,importlib
    data=read_cached(entry,root)
    if data is None:raise ValueError('missing or altered fixed wheel')
    with tempfile.TemporaryDirectory(prefix='.fixed-job-',dir=root) as tmp:
        snapshot=Path(tmp);archive=str(snapshot/(entry['sha256']+'.whl'))
        Path(archive).write_bytes(data);check_bundle(lock,snapshot)
        with zipfile.ZipFile(archive) as z:
            if any(n.lower().endswith(('.pyc','.pyo')) for n in z.namelist()):raise ValueError('precompiled wheel code not supported')
        old_meta=sys.meta_path[:];old_hooks=sys.path_hooks[:];old_path=sys.path[:];before=set(sys.modules)
        try:
            result=import_snapshot(dict(op='import_check',module=module),snapshot,{module:entry},lock,lambda imported:fixed_probe310(module,imported))
            return dict(result,lock=lock)
        finally:
            sys.meta_path[:]=old_meta;sys.path_hooks[:]=old_hooks;sys.path[:]=old_path
            for name in set(sys.modules)-before:
                if name==module or name.startswith(module+'.'):sys.modules.pop(name,None)
            for key in list(sys.path_importer_cache):
                if isinstance(key,str) and (key==archive or key.startswith(archive+os.sep)):sys.path_importer_cache.pop(key,None)
            zipimport._zip_directory_cache.pop(archive,None);importlib.invalidate_caches()

def mobile_dispatch(req):
    op=req['op']
    if op in ('fixed_plan','fixed_file','fixed_stage','fixed_execute'):return fixed_dispatch310(req)
    if op=='resolve':
        roots=parse_requirements(req['requirements'])['roots']
        # Keep the legacy pure py3 tag and native tensor rejection policy, but
        # evaluate PEP508 markers using the actual bundled interpreter.
        result=discover(roots,req['catalog'],req['releases'],'desktop-py3')
        if result['state']=='draft':
            result['lock']['target']=TARGET;lock_entries(result['lock'])
        return result
    if op=='metadata':return mobile_metadata(req['raw'],req['name'],req.get('version'))
    root=mobile_root(req['root'])
    if op=='modules':return mobile_import_plan(root)
    if op=='import_plan':
        module=req.get('module')
        if not isinstance(module,str) or not re.fullmatch(r'[A-Za-z_][A-Za-z0-9_]{0,79}',module):raise ValueError('invalid module name')
        return mobile_import_plan(root,module)
    if op=='verify':
        lock=verified_lock(root);return dict(check_bundle(lock,root),lock=lock)
    if op not in ('cached','file','stage','commit'):raise ValueError('unsupported mobile wheel operation')
    lock=req['lock'];entries=lock_entries(lock)
    if op=='commit':
        result=check_bundle(lock,root)
        atomic_write(root/'lock.json',json.dumps(lock,sort_keys=True).encode());return result
    p=entries[req['name']]
    if op=='cached':
        data=read_cached(p,root)
        if data is not None:_wheel_check(p,data)
        return {'cached':data is not None}
    if op=='file':return mobile_file(req['raw'],p)
    encoded=req['data']
    if not isinstance(encoded,str) or len(encoded)>800000:raise ValueError('wheel data limit')
    data=base64.b64decode(encoded,validate=True)
    _wheel_check(p,data)
    dst=root/(p['sha256']+'.whl')
    if dst.is_symlink():raise ValueError('wheel cache link')
    if not dst.exists() and len(list(root.glob('*.whl')))>=64:raise ValueError('wheel cache full')
    atomic_write(dst,data);return {'cached':True}

def dispatch(raw):
    try:
        result=mobile_dispatch(json.loads(raw))
        return json.dumps({'ok':True,'recipe':dict(result,executed=result.get('executed',False) if result.get('execution_verified') is True else False)},ensure_ascii=False)
    except Exception as exc:return json.dumps({'ok':False,'error':str(exc)[:2000]},ensure_ascii=False)
