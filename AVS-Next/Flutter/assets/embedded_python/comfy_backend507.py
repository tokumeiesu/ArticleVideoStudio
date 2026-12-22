"""Mobile official backend: bounded probe or explicitly approved editor session.
Android runs in the same-UID bound service; iOS metadata only.
Never auto-execute downloaded code. CPU, explicitly approved node snapshots only.
"""
if 'status493' not in globals():
    from comfy_mobile493 import status493, bundled_sites492, context493, registry_candidates513, registry_module513, stable493, apk_site513, manager_mode515, dispatch as dispatch493
    from comfy_source480 import prepare, inventory, read_json
    from comfy_frontend481 import serve_manifest482, dependency_report
else:
    dispatch493=dispatch
if 'shared_model_args509' not in globals():
    from comfy_model_store509 import shared_model_args509,manager_model_args527
import ast, asyncio, stat, hashlib, hmac, importlib.machinery, importlib.util, json, os, re, runpy, shutil, sys, tempfile, time
from pathlib import Path
if 'device527' not in globals():
    from comfy_gpu527 import device527,gpu_environment527,gpu_args527,gpu_probe527,gpu_model_device527,idle_release528


def registry_closure514(req):
    # On mobile the trusted closure helpers are concatenated; host tests import them.
    if 'status495' in globals():
        status,context=status495,context495
    else:
        from comfy_native495 import status495 as status,context495 as context
    manager=manager_mode515(req)
    if (req.get('registry513') is not True and not manager) or req.get('pure_id') is not None:raise ValueError('Registry/Manager mixed closure must replace pure set')
    row=status(req)
    if not row.get('id') or row['id']!=req.get('closure_id514') or row.get('closure_receipt514')!=req.get('closure_receipt514') or row.get('registry_sha513')!=req.get('registry_sha513'):raise ValueError('approved Registry closure changed')
    if manager and row.get('manager515') is not True:raise ValueError('approved Manager closure changed')
    ios = sys.platform=='ios' and req.get('ios_session521') is True
    if row['target']['os']!=('ios' if ios else 'android') or row['signed_build_inputs']:raise ValueError('signed iOS build required; rebuild and resolve dependencies again')
    if row['blockers']:raise ValueError('unresolved Registry closure: '+'; '.join(row['blockers']))
    if row['link_report']['non16k']:raise ValueError('Registry native wheel lacks 16 KiB ELF alignment')
    _,_,_,store,_=context(req)
    return store/row['id']/'site',row


def inputs507(req):
    root=Path(req['root']);commit=req['commit']
    source=prepare(root,commit);front=serve_manifest482(root,commit);candidate=root/commit
    receipt=read_json(candidate/'receipt.json',8192)
    if receipt['sha256']!=req['source_sha256'] or front['wheel_sha256']!=req['wheel_sha256']:
        raise ValueError('approved source/frontend identity changed')
    sites=bundled_sites492();apk=None
    apk=apk_site513()
    if apk is not None and apk not in sites:sites.append(apk)
    pure=None
    if req.get('closure_id514') is not None:
        pure,_=registry_closure514(req);sites.append(pure)
    elif req.get('pure_id') is not None:
        status=status493(req)
        if status.get('id')!=req['pure_id']:raise ValueError('approved pure dependency identity changed')
        if req.get('registry513') is True:
            if status.get('registry_sha513')!=req.get('registry_sha513') or not req.get('registry_sha513'):raise ValueError('approved Registry identity changed')
            if status['blockers']:raise ValueError('unresolved Registry dependencies: '+'; '.join(status['blockers']))
        pure=candidate/('mobile-registry-dependencies513' if req.get('registry513') is True else 'mobile-dependencies493')/status['id']/'site';sites.append(pure)
    roots=source['requirements']
    if manager_mode515(req):
        if req.get('closure_id514') is None or pure is None:raise ValueError('Manager closure required')
        if req.get('shared_models509') is True:raise ValueError('Manager trial must not share model store')
        _,roots,_,_=context493(req)
        if not (pure/'comfyui_manager/__init__.py').is_file() and not (sys.platform=='ios' and req.get('ios_session521') is True and any((p/'comfyui_manager/__init__.py').is_file() for p in sites if p!=pure)):raise ValueError('official Manager module missing')
    if req.get('registry513') is True:
        if pure is None:raise ValueError('combined dependency set required')
        _,roots,_,_=context493(req)
    issues=dependency_report(roots,sites,front['version'])
    if sys.platform=='android' and apk is None:issues.append('APK Python torch wheelhouse missing')
    return candidate,front,sites,apk,pure,issues


def session507(req):
    path=Path(req['session']);nonce=req['nonce']
    if not isinstance(nonce,str) or not re.fullmatch('[0-9a-f]{32}',nonce) or not path.is_absolute() or path.resolve()!=path or path.parent.name!='comfy-mobile-backend507' or not path.name.startswith('session-') or not path.is_dir() or any(path.iterdir()):
        raise ValueError('invalid private backend session')
    return path


async def inspect507(port,nonce,*,persistent=False,manager=False,native536=False):
    import aiohttp
    url='http://127.0.0.1:'+str(port)
    async with aiohttp.ClientSession(timeout=aiohttp.ClientTimeout(total=8),trust_env=False,headers={"X-AVS-Session":nonce} if persistent else {}) as client:
        async def get(path):
            async with client.get(url+path,allow_redirects=False) as response:
                if response.status!=200:raise ValueError('API HTTP '+str(response.status))
                return await response.json()
        if persistent:
            async with client.get(url+'/',allow_redirects=False) as response:
                if response.status!=200 or '<html' not in (await response.text()).lower():raise ValueError('official GUI HTML missing')
        nodes=await get('/object_info');stats=await get('/system_stats')
        if not isinstance(nodes,dict) or not nodes or not all(isinstance(x,dict) for x in nodes.values()) or not isinstance(stats,dict) or not isinstance(stats.get('system'),dict) or not isinstance(stats.get('devices'),list):raise ValueError('official API shape mismatch')
        async with client.ws_connect(url+'/ws?clientId='+nonce,timeout=5) as ws:
            message=await ws.receive_json(timeout=5)
            if not isinstance(message,dict) or message.get('type')!='status' or not isinstance(message.get('data'),dict):raise ValueError('official WebSocket status missing')
        if native536 and not set(NATIVE_CLASSES536)<=set(nodes):raise ValueError('AVS native GPU node registration missing')
        result=dict(nodes=len(nodes),http_verified=True,websocket_verified=True)
        if native536:result['native_nodes536']=list(NATIVE_CLASSES536)
        if manager:
            pattern=r'[vV]?[0-9]+\.[0-9]+(?:\.[0-9]+)?(?:[-+][a-zA-Z0-9.]+)?'
            for route in ('/v2/manager/version','/manager/version','/api/manager/version'):
                async with client.get(url+route,allow_redirects=False) as response:
                    if response.status!=200:continue
                    body=bytearray()
                    async for chunk in response.content.iter_chunked(8193):
                        body.extend(chunk)
                        if len(body)>8192:break
                    if len(body)>8192:continue
                    text=body.decode('utf8').strip()
                    try:
                        value=json.loads(text);text=value.get('version','') if isinstance(value,dict) else value if isinstance(value,str) else text
                    except ValueError:pass
                    if isinstance(text,str) and re.fullmatch(pattern,text):
                        result.update(manager_verified515=True,manager_version515=text);break
            else:raise ValueError('official Manager version API unavailable')
        return result


def report507(session,req,**fields):
    result=dict(nonce=req['nonce'],commit=req['commit'],source_sha256=req['source_sha256'],wheel_sha256=req['wheel_sha256'],pure_id=req.get('pure_id'),runtime_ready=False,model_inference=False,registry_sha513=req.get('registry_sha513'),closure_id514=req.get('closure_id514'),closure_receipt514=req.get('closure_receipt514'),**fields)
    if fields.get('official_backend') is True:result['gpu_device527']=req.get('gpu_device527','cpu')
    if manager_mode515(req):
        result['manager515']=True
        if fields.get('official_backend') is True:result.update(manager_pip_metadata518=True,manager_git518=False)
    temp=session/'result.tmp'
    with temp.open('x',encoding='utf8') as f:
        json.dump(result,f);f.flush();os.fsync(f.fileno())
    temp.rename(session/'result.json')


def snapshot_nodes513(req,data):
    if req.get('registry513') is not True:return []
    if req.get('registry_approved513') is not True or req.get('op')!='mobile_backend_session508':raise ValueError('explicit Registry session approval required')
    base=Path(req['root']).parent;nodes=registry_candidates513(base)
    if not nodes or stable493(nodes)!=req.get('registry_sha513'):raise ValueError('approved Registry candidates changed')
    m=registry_module513();rd=m.root_dir;pd=m.pack_dir;read=m.read_candidate;pub=m.public
    dest=data/'custom_nodes';dest.mkdir();names=[]
    for n in nodes:
        pack=pd(rd(base),n['id']);row=read(pack)
        if row is None or pub(row)!=n:raise ValueError('approved node changed')
        if n['id'].endswith('.disabled') or n['id']=='__pycache__':raise ValueError('unsupported node folder name')
        target=dest/n['id'];shutil.copytree(pack/(n['version']+'-'+n['sha256'])/'tree',target)
        if inventory(target)!=row['files']:raise ValueError('node snapshot mismatch')
        names.append(n['id'])
    if registry_candidates513(base)!=nodes:raise ValueError('node candidates changed during snapshot')
    return names

def snapshot_dependencies514(req,pure,session):
    receipt=read_json(pure.parent/'receipt.json',32*1024**2)
    expected=receipt['files']
    if req.get('closure_id514') is not None:
        if receipt['id']!=req['closure_id514'] or stable493(receipt)!=req['closure_receipt514']:raise ValueError('Registry closure receipt changed')
    elif receipt['id']!=req['pure_id']:raise ValueError('pure dependency identity changed')
    if inventory(pure)!=expected:raise ValueError('dependency snapshot identity changed')
    copy=session/'pure';shutil.copytree(pure,copy)
    if inventory(copy)!=expected or inventory(pure)!=expected:raise ValueError('pure dependency snapshot mismatch')
    return copy


def launch507(req):
    if sys.platform!='android' or req.get('disposable_process') is not True or req.get('approved') is not True:
        raise ValueError('explicit approval and Android disposable process required')
    if req.get('registry513') is True and (req.get('registry_approved513') is not True or req.get('op')!='mobile_backend_session508'):raise ValueError('explicit Registry session approval required')
    if manager_mode515(req) and (req.get('manager_approved515') is not True or req.get('op')!='mobile_backend_session508' or req.get('shared_models509') is True):raise ValueError('explicit isolated Manager session approval required')
    session=session507(req)
    candidate,front,sites,apk,pure,issues=inputs507(req)
    if issues:raise ValueError('official dependencies not satisfied: '+'; '.join(issues))
    # Immutable snapshots of downloaded Python and GUI. APK wheelhouse was hashed above.
    tree=session/'upstream';static=session/'frontend'
    shutil.copytree(candidate/'prepared480/tree',tree);shutil.copytree(candidate/'frontend481/static',static)
    if inventory(tree)!=read_json(candidate/'prepared480/receipt.json',8*1024**2)['files'] or inventory(static)!=front['assets']:raise ValueError('backend snapshot mismatch')
    if pure is not None:
        copy=snapshot_dependencies514(req,pure,session)
        sites=[copy if p==pure else p for p in sites]
    # No shared mutable model directory for the initial editor session or probe.
    data=session/'data';data.mkdir()
    sys.path.extend(str(p) for p in sites if str(p) not in sys.path)
    if manager_mode515(req):
        manager_spec=importlib.util.find_spec('comfyui_manager')
        if manager_spec is None or not manager_spec.origin or Path(manager_spec.origin).resolve()!=(copy/'comfyui_manager/__init__.py').resolve():raise ValueError('Manager import origin mismatch')
    spec=importlib.util.find_spec('torch')
    if spec is None or not spec.origin or not Path(spec.origin).resolve().is_relative_to(apk.resolve()):raise ValueError('APK torch import origin mismatch')
    device=device527(req);gpu_environment527(device)
    import torch
    core=getattr(torch,'_C',None);origin=getattr(core,'__file__',None)
    if not isinstance(origin,str) or not origin.endswith(tuple(importlib.machinery.EXTENSION_SUFFIXES)) or not Path(origin).resolve().is_relative_to(apk.resolve()):raise ValueError('APK torch native core missing')
    if (torch.tensor([1.,2.])+1).tolist()!=[2.,3.]:raise ValueError('CPU Tensor smoke failed')
    gpu_probe527(torch,device)
    names=snapshot_nodes513(req,data)
    if names and (tree/'custom_nodes').exists():
        for name in names:
            if (tree/'custom_nodes'/name).exists():raise ValueError('upstream custom node name collision')
    return run_server507(session,req,tree,static,data,names)


# AVS-only projection of the official history. No new inference API.
MEDIA510=set('png jpg jpeg webp bmp gif mp4 mov webm mkv avi avv m4v 3gp ts mts m2ts mpg mpeg wmv flv wav mp3 flac m4a ogg opus aac aiff aif wma'.split())


def output_rows510(history, root):
    if not isinstance(history,dict):raise ValueError('invalid official history')
    if not root.is_absolute() or root.resolve()!=root or root.is_symlink():raise ValueError('invalid output root')
    rows=[];seen=set()
    def segment(v):return isinstance(v,str) and bool(v) and v not in ('.','..') and not any(c in v for c in '/\\:') and not any(ord(c)<32 or ord(c)==127 for c in v)
    for prompt,job in reversed(list(history.items())):
        if not isinstance(job,dict):continue
        status=job.get('status');outputs=job.get('outputs')
        if not isinstance(status,dict) or status.get('completed') is not True or status.get('status_str')!='success' or not isinstance(outputs,dict):continue
        for node,result in outputs.items():
            if not isinstance(result,dict):continue
            for entries in result.values():
                if not isinstance(entries,list):continue
                for item in entries:
                    if not isinstance(item,dict) or item.get('type')!='output':continue
                    name=item.get('filename');folder=item.get('subfolder','')
                    if not segment(name) or not isinstance(folder,str) or Path(name).suffix.lower().lstrip('.') not in MEDIA510:continue
                    parts=folder.split('/') if folder else []
                    if not all(segment(v) for v in parts):continue
                    parts.append(name);rel='/'.join(parts)
                    if rel in seen:continue
                    try:
                        path=root
                        for v in parts:
                            path=path/v
                            if path.is_symlink():raise ValueError('linked output')
                        info=path.lstat()
                        if not stat.S_ISREG(info.st_mode) or info.st_size<=0 or path.resolve()!=path:continue
                    except (OSError,ValueError):continue
                    seen.add(rel);rows.append(dict(prompt_id=prompt,node_id=node,path=rel,size=info.st_size))
                    if len(rows)>=500:return rows,True
    return rows,False


async def output_catalog510(host,nonce,root):
    import aiohttp
    async with aiohttp.ClientSession(timeout=aiohttp.ClientTimeout(total=12),trust_env=False,headers={'X-AVS-Session':nonce}) as client:
        async def get(path):
            async with client.get('http://'+host+path,allow_redirects=False) as response:
                if response.status!=200:raise ValueError('official API HTTP '+str(response.status))
                body=bytearray()
                async for chunk in response.content.iter_chunked(65536):
                    body.extend(chunk)
                    if len(body)>16*1024**2:raise ValueError('official history metadata too large')
                return json.loads(body)
        queue,history=await asyncio.gather(get('/queue'),get('/history?max_items=100'))
    if not isinstance(queue,dict) or not all(isinstance(queue.get(k),list) for k in ('queue_running','queue_pending')):raise ValueError('invalid official queue')
    rows,limited=output_rows510(history,root)
    return dict(schema=1,running=len(queue['queue_running']),pending=len(queue['queue_pending']),outputs=rows,limited=limited,history_limit=100)


def archive_file511(root, row):
    """Metadata-only identity; never read a whole media file or follow links."""
    if not root.is_absolute() or root.resolve()!=root or not root.is_dir():return None
    try:
        rel=row['path'];size=row['size'];parts=rel.split('/')
        if type(size) is not int or size<=0 or any(not p or p in ('.','..') or any(c in p for c in '\\:') or any(ord(c)<32 or ord(c)==127 for c in p) for p in parts):return None
        path=root
        for part in parts:
            path=path/part
            if path.is_symlink():return None
        info=path.lstat()
        if not stat.S_ISREG(info.st_mode) or info.st_size!=size or path.resolve()!=path or path.suffix.lower().lstrip('.') not in MEDIA510:return None
        modified=info.st_mtime_ns//1_000_000
        if 'modified_ms' in row and row['modified_ms']!=modified:return None
        return dict(path=rel,size=size,modified_ms=modified)
    except (OSError,ValueError,KeyError,TypeError,AttributeError):return None


def persist_outputs511(session,req,catalog):
    """Merge verified completed outputs, atomically replace bounded archive."""
    root=session/'data/output';dest=session/'outputs511.json'
    if not root.is_dir() or root.resolve()!=root or session.resolve()!=session or dest.is_symlink():raise ValueError('invalid archive path')
    previous=[];old=None
    if dest.exists():
        old=read_json(dest,4*1024**2)
        if old.get('schema')!=1 or old.get('commit')!=req['commit'] or not isinstance(old.get('outputs'),list):raise ValueError('archive identity mismatch')
        previous=[row for row in old['outputs'] if isinstance(row,dict) and type(row.get('modified_ms')) is int]
    rows=[];seen=set()
    # Fresh official results take priority. Preserve older completed items even
    # after the upstream history window rolls over or is cleared.
    for row in [*catalog['outputs'],*previous]:
        checked=archive_file511(root,row)
        if checked is None or checked['path'] in seen:continue
        seen.add(checked['path']);rows.append(checked)
    limited=bool(catalog['limited'] or len(rows)>500 or (old and old.get('limited')))
    rows=rows[:500]
    if old and old.get('outputs')==rows and old.get('limited')==limited:return
    value=dict(schema=1,commit=req['commit'],saved_at_ms=int(time.time()*1000),outputs=rows,limited=limited)
    raw=json.dumps(value,ensure_ascii=False,separators=(',',':')).encode()
    if len(raw)>4*1024**2:raise ValueError('archive metadata too large')
    temp=None
    try:
        with tempfile.NamedTemporaryFile(dir=session,prefix='.outputs511-',delete=False) as f:
            temp=Path(f.name);f.write(raw);f.flush();os.fsync(f.fileno())
        os.replace(temp,dest)
    finally:
        if temp is not None:temp.unlink(missing_ok=True)


async def archive_loop511(session,req,host,root):
    # The event loop serializes archive writes. Keep the last successful snapshot
    # if upstream history is temporarily unavailable. Never infer success from files.
    while True:
        try:persist_outputs511(session,req,await output_catalog510(host,req['nonce'],root))
        except Exception:pass
        await asyncio.sleep(2)


def guard508(nonce, binding, output_root=None, archive=None):
    """Per-session capability, not a sandbox. Same-origin UI/API/WS only."""
    from aiohttp import web
    name='avs_'+hashlib.sha256(nonce.encode()).hexdigest()[:16]
    def equal(value):return isinstance(value,str) and hmac.compare_digest(value,nonce)
    @web.middleware
    async def guard(request,handler):
        host=binding.get('host')
        if host is None or request.host!=host or request.headers.get('Origin') not in (None,'http://'+host):
            raise web.HTTPForbidden()
        if request.method=='GET' and request.path=='/' and equal(request.query.get('avs_session')):
            response=web.HTTPFound('/')
            response.set_cookie(name,nonce,httponly=True,samesite='Strict',path='/')
            response.headers['Cache-Control']='no-store';response.headers['Referrer-Policy']='no-referrer'
            return response
        if not (equal(request.cookies.get(name)) or equal(request.headers.get('X-AVS-Session'))):raise web.HTTPForbidden()
        if output_root is not None and request.path=='/avs/outputs510':
            if request.method!='GET':raise web.HTTPMethodNotAllowed(request.method,['GET'])
            try:
                catalog=await output_catalog510(host,nonce,output_root)
                if archive is not None:
                    try:persist_outputs511(*archive,catalog);catalog['archive_saved511']=True
                    except Exception:catalog['archive_saved511']=False
                return web.json_response(catalog,headers={'Cache-Control':'no-store'})
            except Exception:raise web.HTTPBadGateway(text='Official queue/history unavailable')
        return await handler(request)
    return guard


NATIVE_CLASSES536=('AVSNativeWhisper532','AVSNativeDiffusion533','AVSNativeLlm534')
NATIVE_FOLDER536='avs_native_mobile536'

def install_mobile_nodes536(session,req,tree,data,names):
    sources=req.get('native_sources536')
    if sources is None:return list(names)
    if req.get('approved') is not True or req.get('op')!='mobile_backend_session508' or manager_mode515(req):raise ValueError('Native nodes require approved non-Manager session')
    if sys.platform not in ('android','ios') or not isinstance(sources,dict) or set(sources)!={'bridge','whisper_helpers','diffusion_helpers'} or any(not isinstance(v,str) or not 0<len(v.encode())<65536 for v in sources.values()):raise ValueError('Invalid bundled native node source')
    if NATIVE_FOLDER536 in names or (tree/'custom_nodes'/NATIVE_FOLDER536).exists():raise ValueError('AVS native node collision')
    ai=Path(req['root']).parent
    if ai!=session.parent.parent or ai.resolve()!=ai or ai.name!='ai-runtime':raise ValueError('Native model root mismatch')
    folder=data/'custom_nodes'/NATIVE_FOLDER536;folder.mkdir(parents=True,exist_ok=False)
    # Only the shared pure helpers are needed on mobile. Avoid importing the
    # desktop subprocess/worker module on iOS, where subprocess is unsupported.
    for name,source in sources.items():
        if name!='bridge':
            expected={'pcm532','transcript532'} if name=='whisper_helpers' else {'image533'}
            funcs=[node for node in ast.parse(source).body if isinstance(node,ast.FunctionDef) and node.name in expected]
            if len(funcs)!=len(expected) or {node.name for node in funcs}!=expected:raise ValueError('Native helper contract changed')
            source='import json, math, wave\n'+'\n\n'.join(ast.get_source_segment(source,node) for node in funcs)+'\n'
        compile(source,name,'exec');(folder/(name+'.py')).write_text(source,encoding='utf8')
    backend='vulkan' if sys.platform=='android' else 'metal'
    # build_nodes expects Path objects; convert at the generated entry point.
    (folder/'__init__.py').write_text('from pathlib import Path\nfrom .bridge import build_nodes\nNODE_CLASS_MAPPINGS=build_nodes(Path('+repr(str(ai))+'),Path('+repr(str(session))+'),'+repr(backend)+')\nNODE_DISPLAY_NAME_MAPPINGS={"AVSNativeWhisper532":"AVS Whisper (Native GPU)","AVSNativeDiffusion533":"AVS Diffusion (Native GPU)","AVSNativeLlm534":"AVS LLM (Native GPU)"}\n',encoding='utf8')
    return [*names,NATIVE_FOLDER536]

def run_server507(session,req,tree,static,data,names=()):
    device=device527(req);device_args=gpu_args527(device,tree)
    manager=manager_mode515(req)
    if manager and (req.get('op')!='mobile_backend_session508' or req.get('manager_approved515') is not True or req.get('shared_models509') is not False or bool(names)!=bool(req.get('manager_registry524'))):raise ValueError('isolated Manager session required')
    if names and (req.get('registry513') is not True or req.get('registry_approved513') is not True):raise ValueError('explicit Registry session approval required')
    names=install_mobile_nodes536(session,req,tree,data,names)
    model_args=shared_model_args509(req)
    manager_args=manager_model_args527(req,session)
    if manager:
        if 'install_manager518' not in globals():
            from comfy_manager_commands518 import install_manager518 as install518
        else:install518=globals()['install_manager518']
        install518(session,deferred=True)
    from aiohttp.web import TCPSite, AppRunner
    original=TCPSite.start;original_setup=AppRunner.setup;scheduled=False
    persistent=req.get('op')=='mobile_backend_session508';binding={};guard_installed=False
    async def setup(self):
        nonlocal guard_installed
        if guard_installed:raise RuntimeError('multiple backend applications refused')
        self.app.middlewares.insert(0,guard508(req['nonce'],binding,data/'output',(session,req)));guard_installed=True
        await original_setup(self)
    if persistent:AppRunner.setup=setup
    async def check(port):
        try:
            info=await inspect507(port,req['nonce'],persistent=persistent,manager=manager,native536=NATIVE_FOLDER536 in names)
            report507(session,req,official_backend=True,**info,**(dict(persistent=True,port=port,shared_models509=bool(model_args),manager_shared_models527=bool(manager_args)) if persistent else {}))
        except Exception as e:
            report507(session,req,official_backend=False,error=str(e)[:800]);os._exit(1 if persistent else 0)
        if not persistent:os._exit(0)
        await archive_loop511(session,req,'127.0.0.1:'+str(port),data/'output')
    async def start(self):
        nonlocal scheduled
        if self._host!='127.0.0.1' or (persistent and (not guard_installed or scheduled)):raise RuntimeError('unexpected backend bind refused')
        gpu_model_device527(device)
        if not idle_release528():print("AVS automatic model release unavailable",file=sys.stderr,flush=True)
        await original(self)
        sockets=self._server.sockets
        if len(sockets)!=1 or sockets[0].getsockname()[0]!='127.0.0.1':raise RuntimeError('unexpected backend bind')
        if not scheduled:
            scheduled=True;port=sockets[0].getsockname()[1];binding['host']='127.0.0.1:'+str(port)
            asyncio.create_task(check(port))
    TCPSite.start=start
    sys.path.insert(0,str(tree));os.chdir(tree)
    sys.argv=[str(tree/'main.py'),'--listen','127.0.0.1','--port','0','--disable-auto-launch','--disable-all-custom-nodes',*device_args,'--front-end-root',str(static),'--base-directory',str(data),*model_args,*manager_args,*(['--whitelist-custom-nodes',*names] if names else []),*(['--enable-manager'] if manager else [])]
    try:
        runpy.run_path(str(tree/'main.py'),run_name='__main__')
        raise RuntimeError('official backend exited')
    except BaseException as e:
        try:
            if not (session/'result.json').exists():report507(session,req,official_backend=False,error=(type(e).__name__+': '+str(e))[:800])
        finally:os._exit(1)

def dispatch(raw):
    try:
        req=json.loads(raw)
        if req['op'] in ('mobile_backend507','mobile_backend_session508'):result=launch507(req)
        elif req['op']=='mobile_backend_preflight507':
            if sys.platform not in ('android','ios'):raise ValueError('mobile platform required')
            *_,issues=inputs507(req);result=dict(issues=issues,executed=False,runtime_ready=False)
            if manager_mode515(req):result['manager515']=True
            if req.get('registry513') is True:
                nodes=registry_candidates513(Path(req['root']).parent)
                if stable493(nodes)!=req.get('registry_sha513'):raise ValueError('approved Registry candidates changed')
                result['registry_nodes513']=nodes
        else:return dispatch493(raw)
        return json.dumps(dict(ok=True,recipe=result),ensure_ascii=False)
    except Exception as e:return json.dumps(dict(ok=False,error=str(e)[:1000]),ensure_ascii=False)
