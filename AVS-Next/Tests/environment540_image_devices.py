"""Native bridge/PNG output and explicit GPU selection with a simulated device inventory.
No actual GPU or upstream model execution is claimed.
"""
import ctypes as C, pathlib, runpy, subprocess, tempfile, unittest, threading
ROOT=pathlib.Path(__file__).resolve().parents[1]
ASSETS=ROOT/'Flutter/assets/environment/diffusion'
F=runpy.run_path(str(ROOT/'Tests/environment537_gpu_completion.py'))
D=runpy.run_path(str(ASSETS.parent/'diffusion_job.py'))
HEADER=F['HEADER'].replace('Vulkan0\\tfixture\\n','Vulkan0\\tfixture\\nVulkan1\\tsecond\\n').replace('Metal0\\tfixture\\n','Metal0\\tfixture\\nMetal1\\tsecond\\n')
assert 'Vulkan1\\tsecond' in HEADER and 'Metal1\\tsecond' in HEADER
class Tests(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.addClassCleanup(cls.tmp.cleanup);cls.root=pathlib.Path(cls.tmp.name)
  (cls.root/'ggml.h').write_text(F['GGML']);(cls.root/'ggml-backend.h').write_text('#include "ggml.h"\n');(cls.root/'stable-diffusion.h').write_text(HEADER)
  cls.lib=cls.root/'proof.so';subprocess.run(['c++','-std=c++17','-shared','-fPIC','-pthread','-DAVS_DIFFUSION_GPU537=1','-DAVS_DIFFUSION_CUDA302=1','-I'+str(cls.root),str(ASSETS/'AvsDiffusionE11.cpp'),str(ASSETS/'AvsMediaE11.cpp'),'-lz','-o',str(cls.lib)],check=True,timeout=60)
  cls.model=cls.root/'model';cls.model.write_bytes(b'fixture model only')
 def req(self,**kw):return dict(prompt='sample',negative='',width=1024,height=768,steps=60,seed=42)|kw
 def test_native_select_second_and_generate_large(self):
  out=self.root/'big.png';out.unlink(missing_ok=True)
  self.assertEqual(D['generate'](self.lib,self.model,self.req(),out,threading.Event(),'vulkan',device='vulkan1'),'Vulkan1')
  D['png_check'](out,1024,768)
 def test_native_device_selection_rejects_wrong_or_missing(self):
  lib=D['load'](self.lib,'metal');self.assertEqual(D['select_backend'](lib,'metal'),b'Metal0');self.assertEqual(D['select_backend'](lib,'metal','metal1'),b'Metal1')
  for backend,device in [('metal','Vulkan1'),('metal','Metal99'),('vulkan','Vulkan99'),('cuda','CUDA1'),('cpu','Vulkan0')]:
   with self.subTest(backend=backend,device=device),self.assertRaises(ValueError):D['select_backend'](lib,backend,device)
 def test_large_image_bound_and_legacy_video_bound(self):
  D['request'](self.req())
  for kw in ({'width':1088},{'width':1023},{'steps':61},{'steps':0}):
   with self.subTest(kw=kw),self.assertRaises(ValueError):D['request'](self.req(**kw))
  D['video_request'](self.req(width=512,height=512,steps=30,frames=5,fps=8))
  for kw in ({'width':1024,'height':512,'steps':30},{'width':512,'height':512,'steps':31}):
   with self.subTest(kw=kw),self.assertRaises(ValueError):D['video_request'](self.req(frames=5,fps=8,**kw))
 def test_no_proof_no_large_output(self):
  out=self.root/'missing.png';out.unlink(missing_ok=True)
  with self.assertRaisesRegex(RuntimeError,'completion not observed'):D['generate'](self.lib,self.model,self.req(prompt='no-callback',steps=1),out,threading.Event(),'vulkan',device='Vulkan1')
  self.assertFalse(out.exists())
if __name__=='__main__':unittest.main(verbosity=2)
