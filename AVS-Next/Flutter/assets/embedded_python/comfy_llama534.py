"""AVS-owned text node; only the installed, integrity-checked llama.cpp profile.
An explicit GPU device and completed text are evidence of a requested GPU route,
not proof of GPU kernel execution. No acquisition, endpoint or executable inputs.
"""
import contextlib,json,os,re,runpy,signal,subprocess,sys,tempfile,threading,time
from pathlib import Path


def backends534(rid):
    return {'win-x64':('cuda','vulkan'),'linux-x64':('cuda','vulkan'),'linux-arm64':('vulkan',),'osx-arm64':('metal',)}.get(rid,())


def profile534(ai,rid,assets,backend):
    proof=backend.endswith('-proof538');base=backend.removesuffix('-proof538')
    if base not in backends534(rid):raise ValueError('Native LLM GPU backend unavailable for this host; no CPU fallback')
    j=runpy.run_path(str(assets/'llama_job.py'));l=j['L']
    root=ai/'llama'/rid;models=ai/'models'/'llama'
    if any(p.is_symlink() for p in (ai,root.parent,root,models.parent,models)):raise ValueError('Linked LLM profile')
    m=j['validate'](j['read_json'](root/'llm-model.json'))
    model=j['verify_model'](models,m)
    if proof:
        P=runpy.run_path(str(assets/'llama_desktop538.py'));exe=P['admission'](root,rid,base,m['sha'])
    else:exe=l['gpu_verify'](root,backend) if backend in ('cuda','vulkan') else j['runtime'](root,rid)
    return j,root,models,m,model,exe


def index544(index):
    if type(index) is not int or not -1<=index<=63:raise ValueError('GPU index must be -1 (auto) or 0..63')
    return index


def device534(j,exe,backend,device_index=-1):
    devices=j['L']['gpu_probe'](exe,backend)
    if not devices:raise ValueError('No requested GPU device')
    prefix={'cuda':'CUDA','vulkan':'Vulkan','metal':'MTL'}[backend]
    index544(device_index)
    if device_index==-1:ident,name,free=devices[0]
    else:
        matches=[d for d in devices if d[0].casefold()==(prefix+str(device_index)).casefold()]
        if len(matches)!=1:raise ValueError('Requested LLM GPU device unavailable')
        ident,name,free=matches[0]
    if not re.fullmatch(prefix+r'[0-9]+',ident,re.I) or (backend=='metal' and ident!='MTL0'):
        raise ValueError('GPU device mismatch')
    # No RAM/VRAM admission ceiling: runtime loading is the final authority.
    print('Native LLM requested '+backend+' '+ident+' ('+str(free)+' bytes reported free)',flush=True)
    return ident


def stopcheck(stop):
    if stop.is_set():raise getattr(stop,'error',None) or RuntimeError('Native LLM cancelled')


def saved554(root,assets,backend,device_index):
    if device_index!=-1 or not backend.endswith('-proof538'):raise ValueError('Saved physical GPU requires a proof backend and device_index=-1')
    return runpy.run_path(str(assets/'runtime_install.py'))['saved_llama_gpu554'](root,backend.removesuffix('-proof538'))


def worker534(ai,rid,assets,job,beat,backend,device_index=-1,physical=None):
    index544(device_index)
    stop=threading.Event();done=threading.Event()
    def stdin_watch():
        try:os.read(0,1)
        finally:stop.set()
    def heartbeat_watch():
        while not done.wait(.2):
            try:alive=beat.is_file() and time.time()-beat.stat().st_mtime<=45 and not (beat.parent/'avs-native-stop532').exists()
            except OSError:alive=False
            if not alive:stop.set();return
    threading.Thread(target=stdin_watch,daemon=True).start()
    threading.Thread(target=heartbeat_watch,daemon=True).start()
    try:
        # Same lock order as the desktop model import path. Never wait for an installer.
        lock=runpy.run_path(str(assets/'comfy_diffusion533.py'))['setup_lock533']
        root=ai/'llama'/rid;models=ai/'models'/'llama'
        if backend.removesuffix('-proof538') not in backends534(rid) or any(p.is_symlink() for p in (ai,root.parent,root,models.parent,models)):
            raise ValueError('Invalid native LLM profile')
        with lock(models),lock(root):
            stopcheck(stop)
            j,root,models,m,model,exe=profile534(ai,rid,assets,backend)
            proof=backend.endswith('-proof538');base=backend.removesuffix('-proof538')
            kwargs={}
            if physical is not None:
                if saved554(root,assets,backend,device_index)!=physical:raise ValueError('Saved LLM GPU changed before inference')
                _,cuda,metal,vulkan=runpy.run_path(str(assets/'runtime_install.py'))['gpu_selection553'](base,physical)
                kwargs={'cuda_uuid':cuda,'metal_identity':metal,'vulkan_identity':vulkan}
            device=(base if device_index==-1 else base+str(device_index)) if proof else device534(j,exe,backend,device_index);stopcheck(stop)
            request=j['read_json'](job/'request.json',524288)
            if set(request)!= {'messages','max_tokens'}:raise ValueError('Invalid LLM request')
            if (job/'result.json').exists() or (job/'result.json').is_symlink():raise ValueError('Stale LLM result')
            # The server shares the worker process group on POSIX; escalation can
            # terminate both. Normal cancellation still uses the owned server watcher.
            if proof:
                j['request_body'](request);P=runpy.run_path(str(assets/'llama_desktop538.py'));result=P['infer'](exe,model,request,job,stop,heartbeat=beat,device_index=device_index,**kwargs)
            else:result=j['generate'](exe,model,request,stop,device=device,shared_group=True)
            stopcheck(stop)
            if profile534(ai,rid,assets,backend)[1:]!=(root,models,m,model,exe):raise ValueError('Native LLM profile changed during inference')
            if physical is not None and saved554(root,assets,backend,device_index)!=physical:raise ValueError('Saved LLM GPU changed during inference')
            stopcheck(stop)
            with (job/'result.json').open('x',encoding='utf8') as f:
                json.dump({'result':result,'backend':backend,'device':device,'model_sha':m['sha'],'gpu_kernel_proof':False,**({'gpu_graph_completion538':True} if proof else {}),**({'physical_identity554':physical} if physical is not None else {})},f,ensure_ascii=False)
    finally:done.set()


def execute534(ai,rid,assets,job,beat,backend,stop,device_index=-1,physical=None):
    index544(device_index)
    with (job/'native.log').open('wb') as log:
        p=subprocess.Popen([sys.executable,'-I','-S','-B','-u',str(assets/'comfy_llama534.py'),str(ai),rid,str(assets),str(job),str(beat),backend,str(device_index),*([physical] if physical is not None else [])],cwd=job,stdin=subprocess.PIPE,stdout=log,stderr=subprocess.STDOUT,**({'creationflags':subprocess.CREATE_NEW_PROCESS_GROUP} if os.name=='nt' else {'start_new_session':True}))
        try:
            deadline=time.monotonic()+900
            while p.poll() is None:
                if stop.wait(.1):stopcheck(stop)
                if time.monotonic()>deadline:raise TimeoutError('Native LLM timed out')
            stopcheck(stop)
            if p.returncode:
                with (job/'native.log').open('rb') as f:
                    f.seek(0,2);f.seek(max(0,f.tell()-4096));detail=f.read().decode('utf8','replace')
                raise RuntimeError('Native LLM failed: '+detail)
        finally:
            if p.stdin:p.stdin.close()
            try:p.wait(timeout=15)
            except subprocess.TimeoutExpired:
                if os.name=='nt':
                    runpy.run_path(str(assets/'aivis_install.py'))['kill_owned'](p)
                else:
                    try:os.killpg(p.pid,signal.SIGKILL)
                    except ProcessLookupError:pass
                p.wait(timeout=15)


def result534(j,job,m,backend,device_index=-1,physical=None):
    index544(device_index)
    data=j['read_json'](job/'result.json',1024**2)
    proof=backend.endswith('-proof538');base=backend.removesuffix('-proof538')
    keys={'result','backend','device','model_sha','gpu_kernel_proof'}|({'gpu_graph_completion538'} if proof else set())
    if physical is not None:
        keys.add('physical_identity554')
        if not proof or device_index!=-1 or data.get('physical_identity554')!=physical:raise ValueError('Native LLM physical receipt mismatch')
    if set(data)!=keys or (proof and data['gpu_graph_completion538'] is not True) or data['backend']!=backend or data['model_sha']!=m['sha'] or data['gpu_kernel_proof'] is not False:raise ValueError('Native LLM receipt mismatch')
    prefix={'cuda':'CUDA','vulkan':'Vulkan','metal':'MTL'}[base]
    if not isinstance(data['device'],str) or (data['device']!=(base if device_index==-1 else base+str(device_index)) if proof else (not re.fullmatch(prefix+r'[0-9]+',data['device'],re.I) or (device_index!=-1 and data['device'].casefold()!=(prefix+str(device_index)).casefold()))):raise ValueError('Native LLM receipt device mismatch')
    choices=data['result']['choices']
    if not isinstance(choices,list) or len(choices)!=1:raise ValueError('Invalid LLM output')
    text=choices[0]['message']['content']
    if choices[0]['finish_reason']!='stop' or not isinstance(text,str) or not text.strip() or len(text)>48000:raise ValueError('Incomplete LLM output')
    evidence={k:data[k] for k in ('backend','device','model_sha','gpu_kernel_proof')}
    if proof:evidence['gpu_graph_completion538']=True
    if physical is not None:evidence['physical_identity554']=physical
    return text,json.dumps(evidence,ensure_ascii=False)


def build_node534(ai,rid,assets,beat,Stop):
    class AvsNativeLlm534:
        @classmethod
        def INPUT_TYPES(cls):return {'required':{'system':('STRING',{'multiline':True,'default':'Answer the user.'}),'prompt':('STRING',{'multiline':True}),'backend':(list(backends534(rid))+[b+'-proof538' for b in backends534(rid) if (assets/'llama_desktop538.py').is_file()],),'max_tokens':('INT',{'default':512,'min':1,'max':4096})},'optional':{'device_index':('INT',{'default':-1,'min':-1,'max':63}),'use_saved_gpu':('BOOLEAN',{'default':False})}}
        RETURN_TYPES=('STRING','STRING');RETURN_NAMES=('text','execution_receipt_json');FUNCTION='generate';CATEGORY='AVS/Native GPU';DESCRIPTION='Use an installed AVS llama.cpp GPU runtime and selected GGUF. Explicit GPU route, no CPU retry. Select -proof538 for per-decode model graph completion checks (adaptive 4096/8192/16384 context / up to 4096 output). Optional use_saved_gpu requires a proof backend, device_index=-1 and a verified physical GPU saved in AVS Settings. Kernel execution is not independently verified.'
        @classmethod
        def IS_CHANGED(cls,**kwargs):return float('nan')
        def generate(self,system,prompt,backend,max_tokens,device_index=-1,use_saved_gpu=False):
            index544(device_index)
            from comfy import model_management as mm
            stop=Stop(beat,mm.throw_exception_if_processing_interrupted);stopcheck(stop)
            if type(use_saved_gpu) is not bool:raise ValueError('Invalid saved GPU option')
            if use_saved_gpu and (device_index!=-1 or not backend.endswith('-proof538')):raise ValueError('Saved physical GPU requires a proof backend and device_index=-1')
            j,root,models,m,model,exe=profile534(ai,rid,assets,backend)
            physical=saved554(root,assets,backend,device_index) if use_saved_gpu else None
            request={'messages':[{'role':'system','content':system},{'role':'user','content':prompt}],'max_tokens':max_tokens};j['request_body'](request)
            active=beat.parent/'avs-native-active532'
            with active.open('x'):pass
            try:
                mm.unload_all_models();mm.soft_empty_cache();stopcheck(stop)
                with tempfile.TemporaryDirectory(prefix='avs-comfy-llama-',dir=beat.parent) as tmp:
                    job=Path(tmp);(job/'request.json').write_text(json.dumps(request,ensure_ascii=False),encoding='utf8')
                    execute534(ai,rid,assets,job,beat,backend,stop,device_index,physical)
                    if profile534(ai,rid,assets,backend)[1:]!=(root,models,m,model,exe):raise ValueError('Native LLM profile changed')
                    if physical is not None and saved554(root,assets,backend,device_index)!=physical:raise ValueError('Saved LLM GPU changed')
                    result=result534(j,job,m,backend,device_index,physical);stopcheck(stop);return result
            finally:active.unlink(missing_ok=True)
    return AvsNativeLlm534

if __name__=='__main__':
    ai,rid,assets,job,beat,backend,*index=sys.argv[1:]
    if len(index)>2:raise ValueError('Invalid GPU argument')
    worker534(Path(ai),rid,Path(assets),Path(job),Path(beat),backend,int(index[0]) if index else -1,index[1] if len(index)==2 else None)
