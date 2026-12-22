"""CUDA physical identity, live VRAM samples and normal generation routing (simulated driver)."""
import pathlib,runpy,subprocess,tempfile,threading,unittest,json,uuid,ctypes as C
from types import SimpleNamespace
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]; A=ROOT/'Flutter/assets/environment/diffusion'
D=runpy.run_path(str(A.parent/'diffusion_job.py')); G=D['cuda_sample'].__globals__
F=runpy.run_path(str(ROOT/'Tests/environment537_gpu_completion.py'))
IDS=['GPU-'+str(uuid.UUID(int=i)) for i in (1,2)]
def rows(reverse=False):
    ids=IDS[::-1] if reverse else IDS
    return [dict(ordinal=i,uuid=key,arch=89 if key==IDS[0] else 120,free=(4 if key==IDS[0] else 8)*1024**3,total=16*1024**3) for i,key in enumerate(ids)]
class Tests(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.addClassCleanup(cls.tmp.cleanup);p=pathlib.Path(cls.tmp.name);cls.p=p
  (p/'ggml.h').write_text(F['GGML']);(p/'ggml-backend.h').write_text('#include "ggml.h"\n');(p/'stable-diffusion.h').write_text(F['HEADER'].replace('CUDA0\\tfixture\\n','CUDA1\\tsecond\\nCUDA0\\tfixture\\n'))
  cls.lib=p/'lib.so';subprocess.run(['c++','-std=c++17','-shared','-fPIC','-pthread','-DAVS_DIFFUSION_GPU537=1','-DAVS_DIFFUSION_CUDA302=1','-I'+str(p),str(A/'AvsDiffusionE11.cpp'),str(A/'AvsMediaE11.cpp'),'-lz','-o',str(cls.lib)],check=True,timeout=60)
  (p/'cuda-arch.json').write_text('{"architectures":[89,120]}');cls.model=p/'model';cls.model.write_bytes(b'fixture model only')
 def req(self):return dict(prompt='sample',negative='',width=256,height=256,steps=1,seed=42)
 def test_driver_details_and_memory(self):
  def count(out):out._obj.value=2;return 0
  def get(out,i):out._obj.value=i;return 0
  def uid(out,i):out._obj.bytes[:]=uuid.UUID(IDS[i.value][4:]).bytes;return 0
  def handle(key,out):out._obj.value=IDS.index(key.decode())+1;return 0
  def arch(h,ma,mi):ma._obj.value=8 if h.value==1 else 12;mi._obj.value=9 if h.value==1 else 0;return 0
  def mem(h,out):out._obj.total=16*1024**3;out._obj.free=h.value*4*1024**3;return 0
  events=[];driver=SimpleNamespace(cuInit=lambda *_:0,cuDeviceGetCount=count,cuDeviceGet=get,cuDeviceGetUuid_v2=uid)
  nvml=SimpleNamespace(nvmlInit_v2=lambda:0,nvmlDeviceGetHandleByUUID=handle,nvmlDeviceGetCudaComputeCapability=arch,nvmlDeviceGetMemoryInfo=mem,nvmlShutdown=lambda:events.append('shutdown') or 0)
  with patch.dict(G,{'os':SimpleNamespace(name='nt',environ={'SystemRoot':'/fixture'})}),patch.object(C,'CDLL',side_effect=[driver,nvml]):
   self.assertEqual(D['cuda_inventory'](detailed=True),rows());self.assertEqual(events,['shutdown'])
 def test_uuid_resolves_current_ordinal_not_old_ordinal(self):
  with patch.dict(G,{'cuda_inventory':lambda **kw:rows(True)}):
   self.assertEqual(D['cuda_device_by_uuid'](IDS[1]),('cuda0',(120,8*1024**3,16*1024**3)))
   with self.assertRaises(ValueError):D['cuda_device_by_uuid']('cuda1')
   with self.assertRaises(ValueError):D['cuda_device_by_uuid']('GPU-'+str(uuid.UUID(int=3)))
 def test_normal_job_uuid_to_native_second_gpu(self):
  out=self.p/'normal.png'
  with patch.dict(G,{'cuda_inventory':lambda **kw:rows()}):
   self.assertEqual(D['generate'](self.lib,self.model,self.req(),out,threading.Event(),'cuda',device_uuid=IDS[1]),'CUDA1');D['png_check'](out,256,256)
 def test_gpu_mapping_change_discards_output(self):
  out=self.p/'changed.png';samples=iter([rows(),rows(True)])
  with patch.dict(G,{'cuda_inventory':lambda **kw:next(samples)}):
   with self.assertRaisesRegex(ValueError,'mapping changed'):D['generate'](self.lib,self.model,self.req(),out,threading.Event(),'cuda',device_uuid=IDS[1])
  self.assertFalse(out.exists())
 def test_wrong_backend_or_two_selectors_rejected(self):
  for backend,device in [('cpu',None),('vulkan',None),('cuda','cuda0')]:
   with self.assertRaises(ValueError):D['generate'](self.lib,self.model,self.req(),self.p/'invalid.png',threading.Event(),backend,device=device,device_uuid=IDS[0])
  self.assertFalse((self.p/'invalid.png').exists())
 def test_main_passes_uuid_separately_and_legacy_unchanged(self):
  with tempfile.TemporaryDirectory() as t:
   p=pathlib.Path(t);(p/'model.json').write_text('{}');(p/'video-model.json').write_text('{}');calls=[]
   def gen(*a,**kw):calls.append((a,kw))
   with patch.dict(G,{'runtime':lambda *_:self.lib,'recover_cuda_repair':lambda *_:None,'validate':lambda x:{'file':'test'},'verify_model':lambda *_:self.model,'generate':gen}):
    for request in [self.req(),self.req()|{'cuda_uuid545':IDS[1]}]:
     (p/'request.json').write_text(json.dumps(request));D['main'](p,'linux-x64',p,p,'generate',threading.Event(),'cuda')
    self.assertEqual(calls[0][1],{'video':False});self.assertEqual(calls[1][1],{'video':False,'device_uuid':IDS[1]});self.assertEqual(calls[1][0][2],self.req())
    for backend,mode in [('cpu','generate'),('cuda','generate-video')]:
     with self.assertRaises(ValueError):D['main'](p,'linux-x64',p,p,mode,threading.Event(),backend)
   self.assertEqual(len(calls),2)
if __name__=='__main__':unittest.main(verbosity=2)
