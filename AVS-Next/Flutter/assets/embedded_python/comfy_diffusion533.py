"""AVS-owned ComfyUI IMAGE node. Reuse the installed native SD profile.
No model acquisition, arbitrary checkpoint paths, CPU fallback or external server.
Backend selection + generated PNG are evidence, not proof of GPU kernel execution.
"""
import contextlib, json, os, runpy, struct, subprocess, sys, tempfile, threading, time
from pathlib import Path


def profile533(ai, rid, assets):
    worker=runpy.run_path(str(assets/'diffusion_job.py'))
    base=ai/'diffusion'/rid; choice=base/'active-backend282.txt'
    if choice.is_symlink() or not choice.is_file() or choice.stat().st_size>32:
        raise ValueError('Select and verify a native diffusion GPU profile in AVS')
    backend=choice.read_text(encoding='utf8').strip()
    if backend not in ('cuda','vulkan','metal'):raise ValueError('Native diffusion node requires GPU; no CPU fallback')
    revision=worker['profile_revision'](rid,backend);root=base/backend
    if base.is_symlink() or root.is_symlink():raise ValueError('Linked native profile')
    python_record=worker['read_json'](root/'python.json',4096)
    if python_record.get('runtime')!=revision:raise ValueError('Revalidate native diffusion runtime in AVS')
    python=Path(python_record['python'])
    if not python.is_absolute() or not python.is_file():raise ValueError('Configured Python unavailable')
    record=worker['validate'](worker['read_json'](root/'model.json'))
    return worker,base,root,backend,python,record


@contextlib.contextmanager
def setup_lock533(base):
    # Match the app's exclusive install.lock; never wait behind an installer.
    lock=base/'install.lock'
    if lock.is_symlink():raise ValueError('Linked install lock')
    with lock.open('a+b') as f:
        f.seek(0)
        if os.name=='nt':
            import msvcrt
            msvcrt.locking(f.fileno(),msvcrt.LK_NBLCK,1)
            try:yield
            finally:f.seek(0);msvcrt.locking(f.fileno(),msvcrt.LK_UNLCK,1)
        else:
            import fcntl
            fcntl.lockf(f,fcntl.LOCK_EX|fcntl.LOCK_NB)
            try:yield
            finally:fcntl.lockf(f,fcntl.LOCK_UN)


def worker533(ai,rid,assets,job,beat,expected):
    # stdin EOF, app stop file, or heartbeat disappearance => cooperative cancel
    # then terminate this isolated process even if a native kernel never returns.
    stop=threading.Event();done=threading.Event()
    def cancel():
        stop.set()
        if not done.wait(12):os._exit(74)
    def stdin_watch():
        try:os.read(0,1)
        finally:cancel()
    def heartbeat_watch():
        while not done.wait(.2):
            try:alive=beat.is_file() and time.time()-beat.stat().st_mtime<=45 and not (beat.parent/'avs-native-stop532').exists()
            except OSError:alive=False
            if not alive:cancel();return
    threading.Thread(target=stdin_watch,daemon=True).start()
    threading.Thread(target=heartbeat_watch,daemon=True).start()
    try:
        w,base,root,backend,python,record=profile533(ai,rid,assets)
        if backend!=expected or Path(sys.executable).resolve()!=python.resolve() or not (3,10)<=sys.version_info[:2]<=(3,13) or struct.calcsize('P')!=8:raise ValueError('Native worker profile changed')
        with setup_lock533(base):
            w,_,root,backend,python,record=profile533(ai,rid,assets)
            if backend!=expected or Path(sys.executable).resolve()!=python.resolve():raise ValueError('Native profile changed')
            w['check'](stop)
            lib=w['runtime'](root,rid,backend)
            model=w['verify_model'](ai/'models/diffusion',record)
            raw=w['read_json'](job/'request.json');device=raw.pop('device',None);request=w['request'](raw)
            output=job/'image.png'
            if output.exists() or output.is_symlink():raise ValueError('Stale output')
            selected=w['generate'](lib,model,request,output,stop,backend,device=device)
            w['verify_model'](ai/'models/diffusion',record);w['runtime'](root,rid,backend)
            if profile533(ai,rid,assets)[2:]!=(root,backend,python,record):raise ValueError('Native profile changed during generation')
            w['check'](stop)
            with (job/'receipt.json').open('x',encoding='utf8') as f:json.dump({'backend':backend,'model_sha':record['sha'],'gpu_kernel_proof':False,**({'device':selected} if device is not None else {})},f)
    finally:done.set()


def execute533(python,ai,rid,assets,job,beat,backend,stop):
    with (job/'native.log').open('wb') as log:
        p=subprocess.Popen([str(python),'-I','-S','-B','-u',str(assets/'comfy_diffusion533.py'),str(ai),rid,str(assets),str(job),str(beat),backend],cwd=job,stdin=subprocess.PIPE,stdout=log,stderr=subprocess.STDOUT,**({'creationflags':subprocess.CREATE_NEW_PROCESS_GROUP} if os.name=='nt' else {'start_new_session':True}))
        try:
            deadline=time.monotonic()+2700
            while p.poll() is None:
                if stop.wait(.1):raise stop.error or RuntimeError('Native diffusion cancelled')
                if time.monotonic()>deadline:raise TimeoutError('Native diffusion timed out')
            if stop.is_set():raise stop.error or RuntimeError('Native diffusion cancelled')
            if p.returncode:
                with (job/'native.log').open('rb') as f:
                    f.seek(0,2);f.seek(max(0,f.tell()-4096));detail=f.read().decode('utf8','replace')
                raise RuntimeError('Native diffusion failed: '+detail)
        finally:
            if p.stdin:p.stdin.close()
            try:p.wait(timeout=14)
            except subprocess.TimeoutExpired:
                p.kill();p.wait(timeout=5)


def image533(path,w,h,torch,np,Image):
    with Image.open(path) as im:
        if im.format!='PNG' or im.size!=(w,h) or im.mode!='RGB':raise ValueError('Native image format mismatch')
        im.load();array=np.array(im,dtype=np.float32)/255.0
    return torch.from_numpy(array).unsqueeze(0)


def build_node533(ai,rid,assets,beat,Stop):
    class AvsNativeDiffusion533:
        @classmethod
        def INPUT_TYPES(cls):return {'required':{'prompt':('STRING',{'multiline':True}),'negative':('STRING',{'multiline':True,'default':''}),'width':('INT',{'default':512,'min':256,'max':1024,'step':64}),'height':('INT',{'default':512,'min':256,'max':1024,'step':64}),'steps':('INT',{'default':20,'min':1,'max':60}),'seed':('INT',{'default':42,'min':0,'max':2**63-1})},'optional':{'device':('STRING',{'default':'auto'})}}
        RETURN_TYPES=('IMAGE',);FUNCTION='generate';CATEGORY='AVS/Native GPU';DESCRIPTION='Native SD image generation using AVS configured GPU profile. GPU kernels are not independently verified.'
        @classmethod
        def IS_CHANGED(cls,**kwargs):return float('nan')
        def generate(self,prompt,negative,width,height,steps,seed,device='auto'):
            import torch,numpy as np
            from PIL import Image
            from comfy import model_management as mm
            w,_,root,backend,python,record=profile533(ai,rid,assets)
            request=w['request'](dict(prompt=prompt,negative=negative,width=width,height=height,steps=steps,seed=seed))
            if device!='auto':
                import re
                if backend not in ('vulkan','metal','cuda') or not isinstance(device,str) or len(device)>16 or not re.fullmatch(backend+r'[0-9]+',device,re.I):raise ValueError('Use auto or a device matching the configured CUDA/Vulkan/Metal backend')
                request['device']=device
            stop=Stop(beat,mm.throw_exception_if_processing_interrupted)
            if stop.is_set():raise stop.error or RuntimeError('AVS session stopped')
            active=beat.parent/'avs-native-active532'
            with active.open('x'):pass
            try:
                mm.unload_all_models();mm.soft_empty_cache()
                if stop.is_set():raise stop.error or RuntimeError('AVS session stopped')
                with tempfile.TemporaryDirectory(prefix='avs-comfy-diffusion-',dir=beat.parent) as tmp:
                    job=Path(tmp);(job/'request.json').write_text(json.dumps(request),encoding='utf8')
                    execute533(python,ai,rid,assets,job,beat,backend,stop)
                    receipt=w['read_json'](job/'receipt.json',4096)
                    if device!='auto':
                        actual=receipt.pop('device',None)
                        if not isinstance(actual,str) or actual.lower()!=device.lower():raise ValueError('Native device receipt mismatch')
                    if receipt!={'backend':backend,'model_sha':record['sha'],'gpu_kernel_proof':False}:raise ValueError('Native generation receipt mismatch')
                    if profile533(ai,rid,assets)[2:]!=(root,backend,python,record):raise ValueError('Native profile changed')
                    w['png_check'](job/'image.png',width,height)
                    result=image533(job/'image.png',width,height,torch,np,Image)
                    if stop.is_set():raise stop.error or RuntimeError('AVS session stopped')
                    return (result,)
            finally:active.unlink(missing_ok=True)
    return AvsNativeDiffusion533

if __name__=='__main__':
    ai,rid,assets,job,beat,backend=sys.argv[1:]
    worker533(Path(ai),rid,Path(assets),Path(job),Path(beat),backend)
