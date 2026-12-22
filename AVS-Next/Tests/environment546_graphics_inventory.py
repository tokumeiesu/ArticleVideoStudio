"""Actual C++ ABI execution with simulated GGML devices, no real GPU claim."""
import ctypes as C, pathlib,runpy,subprocess,tempfile,threading,unittest,json
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]; A=ROOT/'Flutter/assets/environment/diffusion'
F=runpy.run_path(str(ROOT/'Tests/environment540_image_devices.py'))
D=F['D'];G=D['generate'].__globals__
class Tests(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.addClassCleanup(cls.tmp.cleanup);p=pathlib.Path(cls.tmp.name);cls.p=p
  (p/'ggml.h').write_text(F['F']['GGML']);(p/'ggml-backend.h').write_text('#include "ggml.h"\n');(p/'stable-diffusion.h').write_text(F['HEADER'])
  cls.lib=p/'lib.so';subprocess.run(['c++','-std=c++17','-shared','-fPIC','-pthread','-DAVS_DIFFUSION_GPU537=1','-DAVS_DIFFUSION_INVENTORY546=1','-I'+str(p),str(A/'AvsDiffusionE11.cpp'),str(A/'AvsMediaE11.cpp'),'-lz','-o',str(cls.lib)],check=True,timeout=60)
  cls.model=p/'model';cls.model.write_bytes(b'fixture model only')
 def req(self):return dict(prompt='sample',negative='',width=256,height=256,steps=1,seed=42)
 def test_inventory_filters_devices_and_reports_memory(self):
  self.assertEqual(D['graphics_inventory546'](self.lib,'vulkan'),[dict(name='Vulkan'+str(i),kind='gpu',free=4*1024**3,total=8*1024**3) for i in (0,1)])
  self.assertEqual(D['graphics_inventory546'](self.lib,'metal'),[dict(name='Metal0',kind='shared',free=4*1024**3,total=8*1024**3),dict(name='Metal1',kind='shared',free=None,total=None)])
 def test_wrong_policy_and_small_buffer(self):
  d=C.CDLL(str(self.lib));f=d.avs_diffusion_inventory546
  for policy,cap in [(b'cpu',100),(b'cuda',100),(b'vulkan',1)]:self.assertNotEqual(f(policy,C.create_string_buffer(cap),cap),0)
 def test_generate_selected_gpu_and_reject_no_proof(self):
  for backend,device in [('vulkan','Vulkan1'),('metal','Metal1')]:
   out=self.p/(backend+'.png');self.assertEqual(D['generate'](self.lib,self.model,self.req(),out,threading.Event(),backend,device=device),device);D['png_check'](out,256,256)
   bad=self.p/(backend+'-bad.png')
   with self.assertRaises(RuntimeError):D['generate'](self.lib,self.model,self.req()|{'prompt':'no-callback'},bad,threading.Event(),backend,device=device)
   self.assertFalse(bad.exists())
 def test_main_routes_selection_and_rejects_missing_or_wrong_backend(self):
  with tempfile.TemporaryDirectory() as t:
   p=pathlib.Path(t);(p/'model.json').write_text('{}');(p/'video-model.json').write_text('{}');calls=[]
   with patch.dict(G,{'runtime':lambda *_:self.lib,'recover_cuda_repair':lambda *_:None,'validate':lambda x:{'file':'test'},'verify_model':lambda *_:self.model,'generate':lambda *a,**kw:calls.append((a,kw))}):
    for backend,device,mode,valid in [('vulkan','Vulkan1','generate',True),('metal','Metal1','generate',True),('vulkan','Vulkan99','generate',False),('vulkan','Metal1','generate',False),('cpu','Vulkan1','generate',False),('metal','Metal1','generate-video',False)]:
     (p/'request.json').write_text(json.dumps(self.req()|{'graphics_device546':device}))
     if valid:D['main'](p,'linux-x64',p,p,mode,threading.Event(),backend)
     else:
      with self.assertRaises(ValueError):D['main'](p,'linux-x64',p,p,mode,threading.Event(),backend)
   self.assertEqual([x[1]['device'] for x in calls],['Vulkan1','Metal1'])
 def test_old_revision_not_used_for_new_inventory(self):
  self.assertTrue(D['profile_revision']('linux-x64','vulkan').endswith('inventory546-identity548'));self.assertTrue(D['profile_revision']('osx-arm64','metal').endswith('inventory546-identity549'))
  self.assertFalse(D['profile_revision']('linux-x64','cpu').endswith('inventory546'));self.assertFalse(D['profile_revision']('linux-x64','cuda').endswith('inventory546'))
if __name__=='__main__':unittest.main(verbosity=2)
