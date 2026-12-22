"""App-owned mobile ComfyUI adapters for the existing signed GPU file-job ABIs.
No model acquisition, subprocess, arbitrary model path or CPU retry. The host
holds the common inference lease for the whole editor session. Not a sandbox.
"""
import contextlib, hashlib, json, os, re, sys, tempfile, threading, wave
from pathlib import Path
from .whisper_helpers import pcm532, transcript532
from .diffusion_helpers import image533

FIXED_WHISPER={'tiny':(77691713,'be07e048e1e599ad46341c8d2a135645097a538221678b7acdd1b1919c6e1b21'), 'base':(147951465,'60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe')}
LIBS={'whisper':('libavs_whisper_vulkan530.so','AvsWhisper'), 'llama':('libavs_llama_vulkan529.so','AvsLlama'), 'diffusion':('libavs_diffusion_vulkan291.so','AvsDiffusion')}
NODE_NAMES=('AVSNativeWhisper532','AVSNativeDiffusion533','AVSNativeLlm534')


def regular(path,limit=None):
    if not path.is_absolute() or path.resolve()!=path or not path.is_file() or (limit is not None and path.stat().st_size>limit):raise ValueError('Missing or linked AVS asset: '+path.name)
    return path


def record(path,limit=16384):
    return json.loads(regular(path,limit).read_text(encoding='utf8'))


def profile(ai,kind,backend):
    folder,abi,extension={'whisper':('bundled272',272,'bin'),'llama':('bundled274',274,'gguf'),'diffusion':('bundled289',289,'safetensors')}[kind]
    root=ai/kind/folder;row=record(root/'model-selection.json')
    if not isinstance(row,dict) or row.get('abi')!=abi or row.get('backend')!=backend:raise ValueError('Select and verify '+backend+' '+kind+' in AVS (no CPU fallback)')
    local_whisper=kind=='whisper' and row.get('name')=='local'
    if kind=='whisper' and not local_whisper:
        if row.get('name') not in FIXED_WHISPER:raise ValueError('Invalid Whisper selection')
        size,sha=FIXED_WHISPER[row['name']]
    else:
        spec=row.get('model')
        if not isinstance(spec,dict):raise ValueError('Invalid model descriptor')
        size,sha=spec.get('size'),spec.get('sha')
        if local_whisper and (set(spec)!={'source','file','size','sha'} or spec.get('source')!='local' or type(size) is not int or size<48):raise ValueError('Invalid local Whisper descriptor')
        if not isinstance(spec.get('file'),str) or not spec['file'].lower().endswith('.'+extension):raise ValueError('Invalid model descriptor')
    if type(size) is not int or size<=0 or not isinstance(sha,str) or not re.fullmatch('[0-9a-f]{64}',sha):raise ValueError('Invalid model identity')
    model=regular(root/(sha+'.'+extension))
    if model.stat().st_size!=size:raise ValueError('Model size mismatch')
    with model.open('rb') as f:
        if local_whisper and f.read(4)!=b'lmgg':raise ValueError('Invalid Whisper GGML')
        if kind=='llama' and f.read(4)!=b'GGUF':raise ValueError('Invalid GGUF')
        if kind=='diffusion':
            n=int.from_bytes(f.read(8),'little')
            if not 2<=n<=min(100000000,size-8) or f.read(1)!=b'{':raise ValueError('Invalid safetensors')
        f.seek(0)
        if hashlib.file_digest(f,'sha256').hexdigest()!=sha:raise ValueError('Model SHA-256 mismatch')
    return model,row,sha


def library(kind):
    import ctypes as C
    android,ios=LIBS[kind]
    if sys.platform=='android':
        if sys.getandroidapilevel()<29:raise ValueError('Vulkan requires Android API 29+')
        return C.CDLL(android)
    if sys.platform=='ios':
        app=Path(sys.prefix).resolve(strict=True).parent
        return C.CDLL(str(regular(app/'Frameworks'/(ios+'.framework')/ios)))
    raise ValueError('Mobile GPU library only')


def fn(lib,name,args):
    import ctypes as C
    f=getattr(lib,name);f.argtypes=args;f.restype=C.c_int;return f


def abi(lib,name,expected):
    if fn(lib,name,[])()!=expected:raise ValueError('Native ABI mismatch: '+name)


def native(kind,model,job,backend,values):
    import ctypes as C
    lib=library(kind);s=C.c_char_p; i=C.c_int;marker=os.fsencode(job/'cancel');path=os.fsencode(model)
    if kind=='whisper':
        abi(lib,'avs_whisper_job272_abi',272);abi(lib,'avs_whisper_gpu530_abi',530)
        return fn(lib,'avs_whisper_gpu530',[s]*4)(path,os.fsencode(job/'audio.wav'),os.fsencode(job/'transcript.json'),marker)
    if kind=='llama':
        abi(lib,'avs_llama_job274_abi',274);abi(lib,'avs_llama_gpu529_abi',529)
        system,prompt,limit=values
        if hasattr(lib,'avs_llama_context551_abi'):
            abi(lib,'avs_llama_context551_abi',551)
            return fn(lib,'avs_llama_context551',[s]*5+[i,i])(path,system.encode(),(prompt+'\n/no_think').encode(),os.fsencode(job/'result.txt'),marker,limit,1)
        if limit>512:raise RuntimeError('Mobile LLM ABI 551 required: rebuild the app')
        return fn(lib,'avs_llama_gpu529',[s]*5+[i])(path,system.encode(),(prompt+'\n/no_think').encode(),os.fsencode(job/'result.txt'),marker,limit)
    abi(lib,'avs_diffusion_e11_abi',11003);abi(lib,'avs_diffusion_graph_abi',1);abi(lib,'avs_diffusion_job290_abi',290)
    device=C.create_string_buffer(64);policy=backend.encode()
    if fn(lib,'avs_diffusion_e11_backend',[s,C.POINTER(C.c_char),i])(policy,device,64)!=0 or not re.fullmatch(b'metal[0-9]*' if backend=='metal' else b'vulkan[0-9]+',device.value,re.I):raise ValueError('Diffusion GPU mismatch')
    prompt,negative,w,h,steps,seed=values;error=C.create_string_buffer(4096)
    rc=fn(lib,'avs_diffusion_job290',[s]*6+[i,i,i,C.c_int64,i,i,C.c_float,i,i,C.POINTER(C.c_char),i])(path,prompt.encode(),negative.encode(),os.fsencode(job/'image.png'),marker,policy,w,h,steps,seed,4,0,7.0,0,0,error,4096)
    if rc!=1:raise RuntimeError('Native diffusion failed '+str(rc)+': '+error.value.decode('utf8','replace'))
    return rc


@contextlib.contextmanager
def job_scope(session,mm):
    # Keep the native job on the official worker thread; do not call the
    # upstream interruption API from a watcher thread (it consumes the flag).
    active=session/'avs-native-active536'
    with active.open('x'):pass
    try:
        with tempfile.TemporaryDirectory(prefix='native536-',dir=session) as tmp:
            job=Path(tmp);done=threading.Event()
            def check():
                mm.throw_exception_if_processing_interrupted()
                if (session/'stop521').exists() or (job/'cancel').exists():raise RuntimeError('AVS session stopped')
            def watch():
                # Comfy's processing_interrupted() is non-consuming.
                while not done.wait(.1):
                    try:stop=(session/'stop521').exists() or mm.processing_interrupted()
                    except Exception:stop=True
                    if stop:
                        (job/'cancel').touch();return
            if not callable(getattr(mm,'processing_interrupted',None)):raise RuntimeError('Official interruption contract missing')
            check();mm.unload_all_models();mm.soft_empty_cache();check()
            thread=threading.Thread(target=watch,daemon=True);thread.start()
            try:yield job,check
            finally:done.set();thread.join()
    finally:active.unlink(missing_ok=True)


def build_nodes(ai,session,backend):
    class Node:
        CATEGORY='AVS/Native GPU'
        @classmethod
        def IS_CHANGED(cls,**kwargs):return float('nan')
    class Whisper(Node):
        @classmethod
        def INPUT_TYPES(cls):return {'required':{'audio':('AUDIO',)}}
        RETURN_TYPES=('STRING','STRING');RETURN_NAMES=('text','segments_json');FUNCTION='transcribe'
        def transcribe(self,audio):
            import torch
            from comfy import model_management as mm
            def resample(x,a,b):
                from torchaudio.functional import resample
                return resample(x,a,b)
            with job_scope(session,mm) as (job,check):
                p=profile(ai,'whisper',backend);check();wav=job/'audio.wav';pcm532(audio,wav,torch,resample)
                with wave.open(str(wav),'rb') as f:duration=f.getnframes()/16000
                check();rc=native('whisper',p[0],job,backend,());check()
                if rc!=0:raise RuntimeError('Native Whisper failed '+str(rc))
                if profile(ai,'whisper',backend)!=p:raise ValueError('Model changed')
                result=transcript532(record(job/'transcript.json',8*1024**2),duration);check();return result
    class Llm(Node):
        @classmethod
        def INPUT_TYPES(cls):return {'required':{'system':('STRING',{'multiline':True,'default':'Answer the user.'}),'prompt':('STRING',{'multiline':True}),'backend':([backend],),'max_tokens':('INT',{'default':512,'min':1,'max':4096})}}
        RETURN_TYPES=('STRING','STRING');RETURN_NAMES=('text','execution_receipt_json');FUNCTION='generate'
        def generate(self,system,prompt,backend,max_tokens):
            from comfy import model_management as mm
            if backend!=expected or any(not isinstance(x,str) or '\0' in x for x in (system,prompt)) or len(system.encode())+len(prompt.encode())>262000 or type(max_tokens) is not int or not 1<=max_tokens<=4096:raise ValueError('Unsupported mobile LLM request')
            with job_scope(session,mm) as (job,check):
                p=profile(ai,'llama',backend);check();rc=native('llama',p[0],job,backend,(system,prompt,max_tokens));check()
                if rc!=0:raise RuntimeError('Native LLM failed or output truncated '+str(rc))
                text=regular(job/'result.txt',196608).read_text(encoding='utf8').strip();text=re.sub(r'^<think>\s*</think>\s*','',text).strip()
                if not text or '<think>' in text or '</think>' in text:raise ValueError('Incomplete LLM output')
                if profile(ai,'llama',backend)!=p:raise ValueError('Model changed')
                check();return text,json.dumps({'backend':backend,'model_sha':p[2],'gpu_kernel_proof':False,'native_gpu_matrix_check':True})
    class Diffusion(Node):
        @classmethod
        def INPUT_TYPES(cls):return {'required':{'prompt':('STRING',{'multiline':True}),'negative':('STRING',{'multiline':True,'default':''}),'width':('INT',{'default':512,'min':256,'max':1024,'step':64}),'height':('INT',{'default':512,'min':256,'max':1024,'step':64}),'steps':('INT',{'default':20,'min':1,'max':60}),'seed':('INT',{'default':42,'min':0,'max':2**63-1})},'optional':{'device':('STRING',{'default':'auto'})}}
        RETURN_TYPES=('IMAGE',);FUNCTION='generate'
        def generate(self,prompt,negative,width,height,steps,seed,device='auto'):
            if device!='auto':raise ValueError('Explicit device selection is not supported on mobile; use auto')
            import torch,numpy as np
            from PIL import Image
            from comfy import model_management as mm
            if any(not isinstance(x,str) or len(x.encode())>8192 or any(c in x for c in '\0<>[]') for x in (prompt,negative)) or not prompt.strip() or any(type(x) is not int for x in (width,height,steps,seed)) or any(not 256<=x<=1024 or x%64 for x in (width,height)) or not 1<=steps<=60 or not 0<=seed<2**63:raise ValueError('Unsupported image request')
            with job_scope(session,mm) as (job,check):
                p=profile(ai,'diffusion',backend);check();native('diffusion',p[0],job,backend,(prompt,negative,width,height,steps,seed));check()
                result=image533(regular(job/'image.png',4*1024**2),width,height,torch,np,Image)
                if profile(ai,'diffusion',backend)!=p:raise ValueError('Model changed')
                check();return (result,)
    expected=backend
    return dict(zip(NODE_NAMES,(Whisper,Diffusion,Llm)))
