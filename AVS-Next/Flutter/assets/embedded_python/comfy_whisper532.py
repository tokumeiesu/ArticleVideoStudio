"""AVS-owned desktop ComfyUI AUDIO -> STRING node. No downloads or arbitrary paths.
Uses the selected, verified desktop Whisper GPU profile; no CPU fallback.
"""
import json, math, runpy, tempfile, time, wave
from pathlib import Path

NODE_NAME='avs_native_whisper532'

class Stop532:
    def __init__(self, heartbeat, interrupt):
        self.heartbeat=heartbeat; self.interrupt=interrupt; self.error=None
    def is_set(self):
        try:
            self.interrupt()
            if (self.heartbeat.parent/'avs-native-stop532').exists() or time.time()-self.heartbeat.stat().st_mtime>45: return True
        except Exception as exc:
            self.error=exc; return True
        return False
    def wait(self, seconds):
        time.sleep(seconds); return self.is_set()


def selection532(ai_root, rid, worker, *, record_out=False):
    root=ai_root/'whisper'/rid
    p=root/'model-selection.json'
    if p.is_symlink() or not p.is_file() or p.stat().st_size>65536:
        raise ValueError('Configure the AVS Whisper GPU environment first')
    record=json.loads(p.read_text(encoding='utf8'))
    backend=record.get('backend');name=record.get('name')
    if not worker['allowed'](rid,backend) or not isinstance(name,str) or not (name in ('tiny','base') or name.startswith('local:')):
        raise ValueError('Select and verify a CUDA, Vulkan or Metal Whisper model in AVS')
    return (root, backend, name, record) if record_out else (root, backend, name)


def pcm532(audio, out, torch, resample):
    if not isinstance(audio,dict):raise ValueError('AUDIO required')
    rate=audio.get('sample_rate'); x=audio.get('waveform')
    if type(rate) is not int or not 8000<=rate<=192000 or not isinstance(x,torch.Tensor) or x.ndim!=3 or x.shape[0]!=1 or not 1<=x.shape[1]<=2 or not rate/10<=x.shape[2]<=rate*300:
        raise ValueError('Whisper requires one mono/stereo AUDIO, 0.1–300 seconds')
    x=x.detach().to(device='cpu',dtype=torch.float32)
    if not bool(torch.isfinite(x).all()):raise ValueError('Non-finite AUDIO')
    x=x.mean(dim=1).squeeze(0)
    if rate!=16000:x=resample(x,rate,16000)
    if not 1600<=x.numel()<=4800000 or not bool(torch.isfinite(x).all()):raise ValueError('Resampled AUDIO invalid')
    raw=(x.clamp(-1,1)*32767).round().to(torch.int16).contiguous().numpy().astype('<i2',copy=False).tobytes()
    with wave.open(str(out),'wb') as f:
        f.setparams((1,2,16000,0,'NONE','not compressed'));f.writeframes(raw)


def transcript532(data, duration):
    if not isinstance(data,dict) or not isinstance(data.get('segments'),list) or len(data['segments'])>1000:raise ValueError('Invalid Whisper transcript')
    end=0;chars=0;text=[]
    for row in data['segments']:
        a,b,t=row['start'],row['end'],row['text']
        if type(a) not in (float,int) or type(b) not in (float,int) or not math.isfinite(a) or not math.isfinite(b) or not end<=a<b<=duration+0.02 or not isinstance(t,str) or len(t)>4000:raise ValueError('Invalid Whisper segment')
        end=b;chars+=len(t);text.append(t)
    if chars>60000:raise ValueError('Whisper transcript too large')
    return '\n'.join(text),json.dumps(data,ensure_ascii=False)


def build_node532(ai_root, rid, assets, heartbeat):
    class AvsNativeWhisper532:
        @classmethod
        def INPUT_TYPES(cls):return {'required':{'audio':('AUDIO',)},'optional':{'device_index':('INT',{'default':-1,'min':-1,'max':63}),'use_saved_gpu':('BOOLEAN',{'default':False})}}
        RETURN_TYPES=('STRING','STRING');RETURN_NAMES=('text','segments_json')
        FUNCTION='transcribe';CATEGORY='AVS/Native GPU';DESCRIPTION='Uses the GPU Whisper model already verified in AVS. Optional use_saved_gpu uses a verified CUDA/Metal identity from AVS Settings; device_index must be -1. No CPU fallback or model download.'
        @classmethod
        def IS_CHANGED(cls, **kwargs):return float('nan')
        def transcribe(self,audio,device_index=-1,use_saved_gpu=False):
            import torch
            from comfy import model_management as mm
            def resample(x,a,b):
                from torchaudio.functional import resample
                return resample(x,a,b)
            worker=runpy.run_path(str(assets/'whisper_desktop531.py'))
            worker['M']['gpu_index544'](device_index)
            jobcode=runpy.run_path(str(assets/'whisper_job.py'))
            root,backend,name,record=selection532(ai_root,rid,worker,record_out=True)
            if type(use_saved_gpu) is not bool:raise ValueError('Invalid saved GPU option')
            kwargs={'device_index':device_index} if device_index!=-1 else {}
            if use_saved_gpu:
                if device_index!=-1:raise ValueError('Saved physical GPU requires device_index=-1')
                physical=worker['M']['saved_whisper_gpu554'](record)
                _,cuda,metal,vulkan=worker['M']['gpu_selection553'](backend,physical)
                if vulkan is not None:raise ValueError('Whisper Vulkan physical identity unavailable')
                kwargs={'cuda_uuid':cuda,'metal_identity':metal}
            stop=Stop532(heartbeat,mm.throw_exception_if_processing_interrupted)
            if stop.is_set():raise stop.error or RuntimeError('AVS session stopped')
            exe=worker['verify'](root,rid,backend)
            model=jobcode['local_model'](name) or jobcode['check_model'](ai_root/'models'/'whisper',name)
            # The desktop Comfy session already owns AVS's exclusive inference lease.
            # Unload Comfy weights before launching the independent native worker.
            mm.unload_all_models();mm.soft_empty_cache()
            active=heartbeat.parent/'avs-native-active532'
            with active.open('x'):pass
            try:
                if stop.is_set():raise stop.error or RuntimeError('AVS session stopped')
                with tempfile.TemporaryDirectory(prefix='avs-comfy-whisper-',dir=heartbeat.parent) as tmp:
                    job=Path(tmp);wav=job/'audio.wav';pcm532(audio,wav,torch,resample)
                    with wave.open(str(wav),'rb') as f:duration=f.getnframes()/16000
                    try:data=worker['infer'](exe,model,wav,job,stop,heartbeat=heartbeat,**kwargs)
                    except Exception:
                        if stop.error is not None:raise stop.error
                        raise
                    worker['verify'](root,rid,backend)
                    jobcode['local_model'](name) or jobcode['check_model'](ai_root/'models'/'whisper',name)
                    if use_saved_gpu and selection532(ai_root,rid,worker,record_out=True)!=(root,backend,name,record):raise ValueError('Saved Whisper selection changed during inference')
                    if stop.is_set():raise stop.error or RuntimeError('AVS session stopped')
                    return transcript532(data,duration)
            finally:active.unlink(missing_ok=True)
    return AvsNativeWhisper532


def install532(runtime, ai_root, rid, assets, heartbeat):
    # Generated code only contains trusted app paths, never workflow parameters.
    node=runtime/'custom_nodes'/NODE_NAME;node.mkdir(parents=True,exist_ok=False)
    source=Path(__file__).read_bytes();(node/'bridge.py').write_bytes(source)
    (node/'__init__.py').write_text('from pathlib import Path\nfrom .bridge import build_node532\nNODE_CLASS_MAPPINGS={"AVSNativeWhisper532":build_node532('+','.join([f'Path({str(ai_root)!r})',repr(rid),f'Path({str(assets)!r})',f'Path({str(heartbeat)!r})'])+')}\nNODE_DISPLAY_NAME_MAPPINGS={"AVSNativeWhisper532":"AVS Whisper (Native GPU)"}\n',encoding='utf8')
    diffusion=assets/'comfy_diffusion533.py'
    if diffusion.is_file():
        (node/'diffusion.py').write_bytes(diffusion.read_bytes())
        with (node/'__init__.py').open('a',encoding='utf8') as f:
            f.write('from .diffusion import build_node533\nfrom .bridge import Stop532\nNODE_CLASS_MAPPINGS["AVSNativeDiffusion533"]=build_node533('+','.join([f'Path({str(ai_root)!r})',repr(rid),f'Path({str(assets)!r})',f'Path({str(heartbeat)!r})','Stop532'])+')\nNODE_DISPLAY_NAME_MAPPINGS["AVSNativeDiffusion533"]="AVS Diffusion (Native GPU)"\n')
    llama=assets/'comfy_llama534.py'
    if llama.is_file() and rid in ('win-x64','linux-x64','linux-arm64','osx-arm64'):
        (node/'llama.py').write_bytes(llama.read_bytes())
        with (node/'__init__.py').open('a',encoding='utf8') as f:
            f.write('from .llama import build_node534\nfrom .bridge import Stop532\nNODE_CLASS_MAPPINGS["AVSNativeLlm534"]=build_node534('+','.join([f'Path({str(ai_root)!r})',repr(rid),f'Path({str(assets)!r})',f'Path({str(heartbeat)!r})','Stop532'])+')\nNODE_DISPLAY_NAME_MAPPINGS["AVSNativeLlm534"]="AVS LLM (Native GPU)"\n')
    return NODE_NAME
