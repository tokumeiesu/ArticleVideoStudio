"""Host-side CUDA UUID mapping, multi-architecture build and simulated graph execution."""
import ctypes as C, pathlib, runpy, subprocess, tempfile, threading, unittest, uuid, json
from unittest.mock import patch
from types import SimpleNamespace
ROOT=pathlib.Path(__file__).resolve().parents[1]; A=ROOT/'Flutter/assets/environment/diffusion'
D=runpy.run_path(str(A.parent/'diffusion_job.py')); G=D['cuda_sample'].__globals__
F=runpy.run_path(str(ROOT/'Tests/environment537_gpu_completion.py'))
class Tests(unittest.TestCase):
 def test_inventory_uuid_and_lifetime(self):
  for scenario in ('ok','unmapped','memory-fail','init-fail','override','duplicate'):
   with self.subTest(scenario=scenario):
    events=[];ids=[uuid.UUID(int=2),uuid.UUID(int=1)]
    def count(out):out._obj.value=2;return 0
    def get(out,i):out._obj.value=i;return 0
    def uid(out,i):out._obj.bytes[:]=ids[0 if scenario=='duplicate' else i.value].bytes;return 0
    def init():events.append('init');return int(scenario=='init-fail')
    def handle(u,out):
     # NVML ordering is reversed; assert UUID (not ordinal) is used.
     events.append(u);out._obj.value=1 if u==('GPU-'+str(ids[1])).encode() else 2;return int(scenario=='unmapped')
    def arch(h,ma,mi):ma._obj.value=8 if h.value==2 else 12;mi._obj.value=9 if h.value==2 else 0;return 0
    def memory(h,out):out._obj.total=h.value*8*1024**3;out._obj.free=h.value*4*1024**3;return int(scenario=='memory-fail')
    def shutdown():events.append('shutdown');return 0
    driver=SimpleNamespace(cuInit=lambda *_:0,cuDeviceGetCount=count,cuDeviceGet=get,cuDeviceGetUuid_v2=uid)
    nvml=SimpleNamespace(nvmlInit_v2=init,nvmlDeviceGetHandleByUUID=handle,nvmlDeviceGetCudaComputeCapability=arch,nvmlDeviceGetMemoryInfo=memory,nvmlShutdown=shutdown)
    env={'SystemRoot':'/fixture'}
    if scenario=='override':env['CUDA_VISIBLE_DEVICES']='1'
    with patch.dict(G,{'os':SimpleNamespace(name='nt',environ=env)}),patch.object(C,'CDLL',side_effect=[driver,nvml]) as loader:
     if scenario=='ok':
      self.assertEqual(D['cuda_sample']('CUDA1'),(120,4*1024**3,8*1024**3));self.assertEqual(events,['init',('GPU-'+str(ids[0])).encode(),('GPU-'+str(ids[1])).encode(),'shutdown'])
     else:
      with self.assertRaises((ValueError,RuntimeError)):D['cuda_sample']()
      if scenario=='override':loader.assert_not_called();self.assertEqual(events,[])
      elif scenario=='init-fail':self.assertEqual(events,['init'])
      else:self.assertEqual(events[-1],'shutdown')
 def test_arch_receipt_and_build(self):
  with tempfile.TemporaryDirectory() as t:
   lib=pathlib.Path(t)/'lib.so';lib.touch();p=lib.parent/'cuda-arch.json';p.write_text('{"architectures":[89,120]}')
   D['check_cuda_arch'](lib,120);D['check_cuda_arch'](lib,(89,120))
   for arch in (86,(86,89)):
    with self.assertRaises(ValueError):D['check_cuda_arch'](lib,arch)
   for rid in ('win-x64','linux-x64'):
    args=D['configure_args']('cmake','src','build',rid,'cuda','cc','c++',zlib='z',cuda_sdk='sdk',cuda_arch=(89,120));self.assertIn('-DCMAKE_CUDA_ARCHITECTURES=89;120',args)
   for bad in ((120,89),(89,89),(89,0),'89;120',[]):
    with self.assertRaises(ValueError):D['cuda_arch_list'](bad)
 def test_native_second_device_and_proof(self):
  with tempfile.TemporaryDirectory() as t:
   p=pathlib.Path(t);(p/'ggml.h').write_text(F['GGML']);(p/'ggml-backend.h').write_text('#include "ggml.h"\n');(p/'stable-diffusion.h').write_text(F['HEADER'].replace('CUDA0\\tfixture\\n','CUDA1\\tsecond\\nCUDA0\\tfixture\\n'))
   lib=p/'lib.so';subprocess.run(['c++','-std=c++17','-shared','-fPIC','-pthread','-DAVS_DIFFUSION_GPU537=1','-DAVS_DIFFUSION_CUDA302=1','-I'+str(p),str(A/'AvsDiffusionE11.cpp'),str(A/'AvsMediaE11.cpp'),'-lz','-o',str(lib)],check=True,timeout=60)
   (p/'cuda-arch.json').write_text('{"architectures":[89,120]}');m=p/'model';m.write_bytes(b'fixture model only');out=p/'img.png';req=dict(prompt='sample',negative='',width=256,height=256,steps=1,seed=42)
   with patch.dict(G,{'cuda_inventory':lambda:[(89,4*1024**3,8*1024**3),(120,8*1024**3,16*1024**3)]}):
    self.assertEqual(D['generate'](lib,m,req,out,threading.Event(),'cuda',device='cuda1'),'CUDA1');D['png_check'](out,256,256)
    for device in ('cuda2','cuda01','Vulkan0'):
     with self.assertRaises(ValueError):D['generate'](lib,m,req,p/'bad.png',threading.Event(),'cuda',device=device)
    with self.assertRaisesRegex(RuntimeError,'completion not observed'):D['generate'](lib,m,req|{'prompt':'no-callback'},p/'bad.png',threading.Event(),'cuda',device='cuda1')
    self.assertFalse((p/'bad.png').exists())
 def test_linux_repair_publishes_and_rolls_back(self):
  with tempfile.TemporaryDirectory() as t:
   root=pathlib.Path(t);target=root/D['LINUX_CUDA_REVISION'];target.mkdir();(target/'old').touch();(root/'python.json').write_text('old')
   candidate=root/'candidate';candidate.mkdir();(candidate/'new').touch()
   with patch.dict(D['M'],{'verify':lambda *args: (_ for _ in ()).throw(ValueError('bad Linux fixture'))}):
    with self.assertRaises(ValueError):D['publish_cuda_repair'](root,candidate,target,threading.Event())
   self.assertTrue((target/'old').exists());self.assertEqual((root/'python.json').read_text(),'old');self.assertFalse((target/'new').exists())
   candidate.mkdir();(candidate/'new').touch()
   def verify(path,revision,name):self.assertEqual((path,revision,name),(target,D['LINUX_CUDA_REVISION'],'libavs_diffusion.so'))
   with patch.dict(D['M'],{'verify':verify}):D['publish_cuda_repair'](root,candidate,target,threading.Event())
   self.assertTrue((target/'new').exists());self.assertFalse((root/'python.json').exists())
 def test_legacy_repair_refuses_without_mutation(self):
  with tempfile.TemporaryDirectory() as t:
   p=pathlib.Path(t);b=p/'.cuda-repair-backup-old';b.mkdir();(b/D['REPAIR_MARKER']).write_text('{"schema":303,"runtime":true,"selection":false}');(b/'runtime').mkdir();(b/'runtime'/'old').write_text('old')
   with self.assertRaises(ValueError):D['recover_cuda_repair'](p)
   self.assertEqual((b/'runtime'/'old').read_text(),'old')
if __name__=='__main__':unittest.main(verbosity=2)
