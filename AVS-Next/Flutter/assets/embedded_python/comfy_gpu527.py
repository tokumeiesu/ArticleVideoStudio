"""Explicit official ComfyUI device admission. A device probe is NOT model inference."""
import os, sys, math
from pathlib import Path

def device527(req):
    device=req.get('gpu_device527','cpu')
    allowed={'win32':('cpu','cuda','vulkan'),'linux':('cpu','cuda','vulkan'),'darwin':('cpu','mps'),'ios':('cpu','mps'),'android':('cpu','vulkan')}
    if not isinstance(device,str) or device not in allowed.get(sys.platform,('cpu',)):
        raise ValueError('unsupported official GPU device: '+str(device))
    if device!='cpu' and req.get('approved') is not True:raise ValueError('explicit GPU session approval required')
    return device

def gpu_environment527(device):
    if device!='cuda':os.environ['CUDA_VISIBLE_DEVICES']=''
    os.environ['PYTORCH_ENABLE_MPS_FALLBACK']='0'

def gpu_args527(device,tree):
    if device=='cpu':return ['--cpu']
    if device=='vulkan':
        import ast
        p=Path(tree)/'comfy/cli_args.py'
        if not p.is_file():raise ValueError('official Vulkan CLI unavailable')
        code=ast.parse(p.read_text(encoding='utf8'))
        if not any(isinstance(n,ast.Call) and isinstance(n.func,ast.Attribute) and n.func.attr=='add_argument' and any(isinstance(v,ast.Constant) and v.value=='--vulkan' for v in n.args) for n in ast.walk(code)):
            raise ValueError('official Vulkan CLI unavailable; use AVS native Vulkan inference instead')
        return ['--vulkan']
    return []

def gpu_probe527(torch,device):
    if device=='cpu':return
    if device=='cuda' and (not torch.cuda.is_available() or not torch.version.cuda or getattr(torch.version,'hip',None)):
        raise ValueError('NVIDIA CUDA runtime unavailable; CPU fallback refused')
    if device=='mps' and (not torch.backends.mps.is_built() or not torch.backends.mps.is_available()):
        raise ValueError('Metal MPS runtime unavailable; CPU fallback refused')
    with torch.inference_mode():
        def transfer(x):
            return x.vulkan() if device=='vulkan' and callable(getattr(x,'vulkan',None)) else x.to(device)
        x=transfer(torch.tensor([[[[1.,2.,3.],[4.,5.,6.],[7.,8.,9.]]]],dtype=torch.float32))
        w=transfer(torch.tensor([[[[1.,0.],[0.,1.]]]],dtype=torch.float32))
        y=torch.nn.functional.conv2d(x,w)
        if any(str(t.device.type)!=device for t in (x,w,y)):raise ValueError('GPU tensor device mismatch; CPU fallback refused')
        if device=='cuda':torch.cuda.synchronize()
        elif device=='mps':torch.mps.synchronize()
        v=y.detach().to('cpu').reshape(-1).tolist()
        if tuple(y.shape)!=(1,1,2,2) or len(v)!=4 or any(not math.isfinite(a) or abs(a-b)>1e-4 for a,b in zip(v,(6.,8.,12.,14.))):raise ValueError('GPU numerical probe failed')

def gpu_model_device527(device):
    if device=='cpu':return 'cpu'
    mm=sys.modules.get('comfy.model_management')
    if mm is None or not callable(getattr(mm,'get_torch_device',None)):raise ValueError('official model device not available')
    actual=str(mm.get_torch_device().type)
    if actual!=device:raise ValueError('official model device mismatch: '+actual+' != '+device)
    return actual


def idle_release528():
    # Schedule the official worker's own cache-release flags, never unload
    # models directly from a HTTP or UI thread. Only after the last job.
    import functools
    server=sys.modules.get('server')
    queue=getattr(getattr(getattr(server,'PromptServer',None),'instance',None),'prompt_queue',None)
    if queue is None or not all(callable(getattr(queue,n,None)) for n in ('task_done','get_tasks_remaining','set_flag','get_flags')):
        return False
    old=queue.task_done
    if getattr(old,'avs_release528',False):return True
    @functools.wraps(old)
    def completed(*args,**kwargs):
        result=old(*args,**kwargs)
        try:
            if queue.get_tasks_remaining()==0:
                queue.set_flag('unload_models',True)
                queue.set_flag('free_memory',True)
        except Exception as e:
            print('AVS idle release scheduling failed: '+str(e),file=sys.stderr,flush=True)
        return result
    completed.avs_release528=True
    queue.task_done=completed
    return True
