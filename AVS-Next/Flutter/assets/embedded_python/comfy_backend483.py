"""Official ComfyUI desktop bootstrap. Explicitly approved, not a sandbox.
The source cache is never executed in place. No system Python or pip.
"""
import stat, hmac, hashlib, json, os, re, shutil, sys, runpy, threading, time, zipfile
from pathlib import Path
from comfy_source480 import prepare, inventory, read_json, digest, parts
from comfy_frontend481 import serve_manifest482, dependency_report


def approved_assets(root,req):
    commit=req['commit'];source=prepare(root,commit);front=serve_manifest482(root,commit)
    candidate=root/commit;receipt=read_json(candidate/'receipt.json',8192)
    if req.get('approved') is not True or req.get('source_sha256')!=receipt['sha256'] or req.get('wheel_sha256')!=front['wheel_sha256']:raise ValueError('explicit approval of current source/frontend hashes required')
    return candidate,source,front


def verified_sites(base,scratch):
    import native_torch as nt
    import dependency_setup as ds
    import torch_extensions475 as ext
    root=base/'native-torch-v1';descriptor=nt.record(root);site=root/'installed/site'
    versions={p['name']:p['version'] for p in descriptor['packages']}
    reserved={name.removesuffix('.py') for names in nt.ROOTS.values() for name in names}
    # Reuse the existing approved cache, if present; never install into the fixed torch tree.
    cache=base/'torch-wheel-cache-v1'/hashlib.sha256(json.dumps(descriptor,sort_keys=True,separators=(',',':')).encode()).hexdigest()
    sites=[site]
    if cache.parent.is_symlink() or cache.is_symlink():raise ValueError('invalid dependency cache')
    if not (cache/'lock.json').exists():return sites
    lock=ds.verified_lock(cache);entries=ds.lock_entries(lock);extra=lock.get('extensions475');extras=None
    if 'requested_extras477' in lock:extras=ext.extras_map477(lock['requested_extras477'],set(entries)|set(ext.entries(extra) if extra else {}))
    if extra:
        if set(entries)&set(ext.entries(extra)):raise ValueError('duplicate wheel package')
        dest=scratch/'extensions';dest.mkdir()
        more,owners=ext.inspect(extra,cache/'extensions475',versions,reserved,dest,extras477=extras)
        versions.update(more);reserved.update(owners);sites.append(dest)
    snap=scratch/'pure';snap.mkdir()
    for item in entries.values():
        data=ds.read_cached(item,cache)
        if data is None:raise ValueError('missing or altered wheel: '+item['name'])
        (snap/(item['sha256']+'.whl')).write_bytes(data)
    ds.check_bundle(lock,snap,versions,reserved,extras)
    dest=scratch/'pure-site';dest.mkdir();seen=set()
    for item in entries.values():
        with zipfile.ZipFile(snap/(item['sha256']+'.whl')) as z:
            for f in z.infolist():
                rel=parts(f.filename);key='/'.join(rel).casefold()
                if key in seen and not f.is_dir():raise ValueError('pure wheel collision')
                seen.add(key)
                if f.is_dir():continue
                target=dest.joinpath(*rel);target.parent.mkdir(parents=True,exist_ok=True)
                with z.open(f) as src,target.open('xb') as out:shutil.copyfileobj(src,out)
    sites.append(dest)
    return sites


def watchdog(path):
    # Best effort orphan cleanup if the app disappears or stops heartbeats.
    while True:
        time.sleep(2)
        try:age=time.time()-path.stat().st_mtime
        except OSError:age=1000
        if age>45:os._exit(73)


# Extra paths are lookup locations, not a read-only security boundary. Keep
# default download paths and custom_nodes in the isolated Manager session.
MODEL_CATEGORIES526={
    'checkpoints':('checkpoints',),'text_encoders':('text_encoders','clip'),
    'diffusion_models':('diffusion_models','unet'),'clip_vision':('clip_vision',),
    'configs':('configs',),'controlnet':('controlnet','t2i_adapter'),
    'embeddings':('embeddings',),'loras':('loras',),'upscale_models':('upscale_models',),
    'vae':('vae',),'vae_approx':('vae_approx',),'audio_encoders':('audio_encoders',),
    'model_patches':('model_patches',),'style_models':('style_models',),
    'hypernetworks':('hypernetworks',),'photomaker':('photomaker',),
    'gligen':('gligen',),'classifiers':('classifiers',),'latent_upscale_models':('latent_upscale_models',),
    'diffusers':('diffusers',),'background_removal':('background_removal',),'frame_interpolation':('frame_interpolation',),
    'geometry_estimation':('geometry_estimation',),'optical_flow':('optical_flow',),'detection':('detection',),
}

def manager_model_config526(base,scratch):
    import stat
    from comfy_registry485 import manager_link490
    root=base/'comfy-models-v1'/'models'
    for p in (base,root.parent,root):
        if manager_link490(p):raise ValueError('linked shared model root')
        p.mkdir(exist_ok=True)
        if not p.is_dir():raise ValueError('invalid shared model root')
    config={'is_default':False}
    def fail(exc):raise exc
    for category,dirs in MODEL_CATEGORIES526.items():
        paths=[]
        for name in dirs:
            p=root/name
            if manager_link490(p):raise ValueError('linked shared model category: '+name)
            if not p.exists():continue
            if not p.is_dir():raise ValueError('invalid shared model category: '+name)
            for parent,children,files in os.walk(p,followlinks=False,onerror=fail):
                for n in children+files:
                    asset=Path(parent)/n;mode=asset.lstat().st_mode
                    if manager_link490(asset) or not (stat.S_ISDIR(mode) or stat.S_ISREG(mode)):
                        raise ValueError('linked or special shared model asset: '+n)
            paths.append(name)
        if paths:config[category]='\n'.join(paths)
    if len(config)==1:return None
    # JSON is a YAML subset. Relative category names are fixed; reject path
    # expansion ambiguities instead of silently redirecting the common store.
    path=str(root.absolute())
    if any(c in path for c in ('\n','\r','$','%')):raise ValueError('ambiguous shared model root')
    config['base_path']=path
    output=scratch/'avs-manager-model-paths526.yaml'
    with output.open('x',encoding='utf-8') as f:json.dump({'avs_shared_models':config},f,ensure_ascii=True)
    return output

MEDIA510=set('png jpg jpeg webp bmp gif mp4 mov webm mkv avi avv m4v 3gp ts mts m2ts mpg mpeg wmv flv wav mp3 flac m4a ogg opus aac aiff aif wma'.split())


def output_rows528(history, root):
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
                    seen.add(rel);rows.append(dict(prompt_id=prompt,node_id=node,path=rel,size=info.st_size,modified_ms=info.st_mtime_ns//1000000))
                    if len(rows)>=500:return rows,True
    return rows,False


def desktop_catalog528(queue,root):
    running,pending=queue.get_current_queue()
    rows,limited=output_rows528(queue.get_history(max_items=100),root)
    return dict(schema=1,running=len(running),pending=len(pending),outputs=rows,limited=limited)


def launch(root,base,req):
    if sys.platform not in ('linux','darwin','win32'):raise ValueError('desktop host only')
    if not re.fullmatch(r'[0-9a-f]{32}',str(req.get('nonce',''))):raise ValueError('invalid session nonce')
    scratch=Path.cwd();heartbeat=scratch/'avs-backend-heartbeat';nonce=req['nonce']
    if not heartbeat.is_file() or heartbeat.is_symlink() or heartbeat.read_text()!=nonce:raise ValueError('missing session heartbeat')
    threading.Thread(target=watchdog,args=(heartbeat,),daemon=True).start()
    from comfy_gpu527 import device527,gpu_environment527,gpu_args527,gpu_probe527,gpu_model_device527,idle_release528
    device=device527(req)
    if (device=='cuda')!=(req.get('torch_profile527')=='cu128') or (device=='cuda' and not req.get('dependency_id')):raise ValueError('approved CUDA wheel and dependency profile required')
    if device=='cuda':
        from native_torch import PROFILE527
        if PROFILE527!='cu128':raise ValueError('CUDA profile not active')
    candidate,source,front=approved_assets(root,req)
    from comfy_dependencies484 import manager_mode489,manager_requirements489
    manager=manager_mode489(req)
    combined=req.get('manager_registry525',False)
    if type(combined) is not bool:raise ValueError('invalid combined Manager mode')
    registry_requested=req.get('registry_approved486') is True or 'registry_nodes486' in req
    if manager and (req.get('manager_approved489') is not True or not req.get('dependency_id') or combined!=registry_requested or (combined and (req.get('registry_approved486') is not True or not req.get('registry_nodes486')))):
        raise ValueError('Manager requires explicit approval of the exact dependency and node set')
    if combined and not manager:raise ValueError('combined mode requires Manager')
    shared=req.get('manager_shared_models526',False)
    if type(shared) is not bool or shared and not manager:raise ValueError('invalid Manager shared model mode')
    if manager:
        from comfy_registry485 import selected517
        if bool(selected517(base))!=combined:raise ValueError('Manager enabled Registry selection changed')
    registry=None
    if req.get('registry_approved486') is True or 'registry_nodes486' in req:
        from comfy_registry485 import launch_combined
        sites,runtime,names=launch_combined(root,base,req,scratch)
        registry=(runtime,names)
    elif req.get('dependency_id') is not None:
        from comfy_dependencies484 import launch_sites
        sites=launch_sites(root,base,req,scratch)
    else:sites=verified_sites(base,scratch)
    missing=dependency_report(source['requirements']+(manager_requirements489(candidate) if manager else []),sites,front['version'])
    if missing:raise ValueError('official dependencies not satisfied:\n'+'\n'.join(missing))
    tree=scratch/'upstream';shutil.copytree(candidate/'prepared480/tree',tree)
    if inventory(tree)!=read_json(candidate/'prepared480/receipt.json',8*1024**2)['files']:raise ValueError('source snapshot mismatch')
    static=scratch/'frontend';shutil.copytree(candidate/'frontend481/static',static)
    if inventory(static)!=front['assets']:raise ValueError('frontend snapshot mismatch')
    if manager:
        from comfy_registry485 import manager_session490
        data=manager_session490(base,nonce,create=True)
    else:data=base/'comfy-models-v1';data.mkdir(exist_ok=True)
    if data.is_symlink():raise ValueError('linked data root')
    # Use the same model store as 00.478; isolate mutable data from immutable release files.
    for n in ('models','input','output','temp','user','custom_nodes'):
        p=data/n;p.mkdir(exist_ok=True)
        if p.is_symlink():raise ValueError('linked ComfyUI data directory')
    sys.path[0:0]=[str(tree),*(str(s) for s in sites)]
    if sys.platform=='win32':dll=os.add_dll_directory(str(sites[0]/'torch/lib'))
    gpu_environment527(device)
    device_args=gpu_args527(device,tree)
    # Observe the actual listening socket of aiohttp, avoiding a reserve/release port race.
    from aiohttp import web
    from aiohttp.web import TCPSite,AppRunner
    original_setup=AppRunner.setup
    installed=False
    async def catalog(request):
        token=request.headers.get('X-AVS-Session','')
        if not re.fullmatch(r'[0-9a-f]{32}',token) or not hmac.compare_digest(token,nonce):raise web.HTTPForbidden()
        try:
            from server import PromptServer
            return web.json_response(desktop_catalog528(PromptServer.instance.prompt_queue,(data/'output').absolute()))
        except Exception:raise web.HTTPBadGateway(text='Official history unavailable')
    async def setup(self):
        nonlocal installed
        if installed:raise RuntimeError('multiple desktop applications refused')
        self.app.router.add_get('/avs/outputs510',catalog);installed=True
        await original_setup(self)
    AppRunner.setup=setup
    original=TCPSite.start
    async def start(self):
        if device!='cpu':
            import importlib.machinery
            import torch
            origin=getattr(torch._C,'__file__','')
            if not Path(torch.__file__).resolve().is_relative_to(sites[0].resolve()) or not isinstance(origin,str) or not origin.endswith(tuple(importlib.machinery.EXTENSION_SUFFIXES)) or not Path(origin).resolve().is_relative_to(sites[0].resolve()):raise ValueError('verified GPU torch origin mismatch')
            gpu_probe527(torch,device)
        gpu_model_device527(device)
        if not idle_release528():print("AVS automatic model release unavailable",file=sys.stderr,flush=True)
        await original(self)
        for sock in self._server.sockets:
            host,port=sock.getsockname()[:2]
            if host!='127.0.0.1':raise RuntimeError('unexpected non-loopback bind')
            print('AVS_COMFY483 '+nonce+' '+str(port),flush=True)
    TCPSite.start=start
    os.chdir(tree)
    sys.argv=[str(tree/'main.py'),'--listen','127.0.0.1','--port','0','--disable-auto-launch','--disable-all-custom-nodes',*device_args,'--front-end-root',str(static),'--base-directory',str(data)]
    if manager:sys.argv.append('--enable-manager')
    if shared:
        config=manager_model_config526(base,scratch)
        if config is not None:sys.argv.extend(['--extra-model-paths-config',str(config)])
    rid=req.get('avs_native_rid532')
    if rid is not None and not manager:
        import platform
        machine=platform.machine().lower()
        expected={'win32':'win','linux':'linux','darwin':'osx'}[sys.platform]+'-'+('arm64' if machine in ('arm64','aarch64') else 'x64' if machine in ('amd64','x86_64') else 'unsupported')
        if rid!=expected or rid not in ('win-x64','linux-x64','linux-arm64','osx-x64','osx-arm64'):raise ValueError('Native node host mismatch')
        assets=scratch/'avs-native532'
        if not (assets/'comfy_diffusion533.py').is_file():raise ValueError('Missing AVS native diffusion bridge; update embedded Python')
        if rid in ('win-x64','linux-x64','linux-arm64','osx-arm64') and not all((assets/n).is_file() for n in ('comfy_llama534.py','llama_job.py')):raise ValueError('Missing AVS native LLM bridge; update embedded Python')
        bridge=runpy.run_path(str(assets/'comfy_whisper532.py'))
        runtime,names=registry if registry is not None else (scratch/'avs-native-runtime532',[])
        name=bridge['install532'](runtime,base.parent,rid,assets,heartbeat)
        registry=(runtime,[*names,name])
    if registry is not None:
        runtime,names=registry
        if manager:
            # Keep the approved snapshots in the actual Manager session inbox,
            # so later Manager acquisitions are visible to the existing handoff.
            # Never point Manager at the immutable Registry cache.
            for name in names:
                shutil.move(str(runtime/'custom_nodes'/name),str(data/'custom_nodes'/name))
            runtime=data
        # Official CLI isolates custom_nodes while retaining the shared model/data paths.
        sys.argv[sys.argv.index('--base-directory')+1]=str(runtime)
        sys.argv.extend(['--models-directory',str(data/'models'),'--input-directory',str(data/'input'),'--output-directory',str(data/'output'),'--temp-directory',str(data/'temp'),'--user-directory',str(data/'user'),'--whitelist-custom-nodes',*names])
    runpy.run_path(str(tree/'main.py'),run_name='__main__')
    raise RuntimeError('official backend exited')
