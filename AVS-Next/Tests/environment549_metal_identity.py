"""Actual native ABI and image path with a stub for macOS-specific registry APIs.
The Objective-C++ Apple SDK implementation and real hardware are not tested here.
"""
import ctypes, pathlib,runpy,subprocess,tempfile,threading,unittest,os,json
from unittest.mock import patch,Mock
ROOT=pathlib.Path(__file__).resolve().parents[1];A=ROOT/'Flutter/assets/environment/diffusion'
F=runpy.run_path(str(ROOT/'Tests/environment540_image_devices.py'));D=F['D'];G=D['generate'].__globals__
ID='12345678-1234-1234-1234-123456789abc:0000000000000001'
STUB='''#include <string>
#include <cstdlib>
std::string avs_metal_boot_identity549(){const char* p=std::getenv("AVS_TEST_METAL_ID");return p?p:"'''+ID+'''";}
'''
class MetalIdentity(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.addClassCleanup(cls.tmp.cleanup);p=pathlib.Path(cls.tmp.name);cls.p=p
  (p/'ggml-backend.h').write_text('#include "ggml.h"\n');(p/'stable-diffusion.h').write_text(F['HEADER']);(p/'stub.cpp').write_text(STUB)
  cls.libs={}
  for multi in (False,True):
   header=F['F']['GGML']
   if not multi:header=header.replace('{"Metal1",2}','{"unused",0}')
   (p/'ggml.h').write_text(header);lib=p/('multi.so' if multi else 'single.so')
   subprocess.run(['c++','-std=c++17','-shared','-fPIC','-fvisibility=hidden','-pthread','-DAVS_DIFFUSION_GPU537=1','-DAVS_DIFFUSION_INVENTORY546=1','-DAVS_METAL_IDENTITY549=1','-I'+str(p),str(A/'AvsDiffusionE11.cpp'),str(A/'AvsMediaE11.cpp'),str(p/'stub.cpp'),'-lz','-o',str(lib)],check=True,timeout=60)
   cls.libs[multi]=lib
  cls.model=p/'model';cls.model.write_bytes(b'fixture model only')
 def req(self):return dict(prompt='sample',negative='',width=256,height=256,steps=1,seed=42)
 def test_one_device_and_multi_device_refusal(self):
  self.assertEqual(D['metal_identity549'](self.libs[False]),{'metal0':ID});self.assertEqual(D['graphics_inventory548'](self.libs[False],'metal')[0]['metal_boot_id'],ID)
  self.assertEqual(D['metal_identity549'](self.libs[True]),{});self.assertNotIn('metal_boot_id',D['graphics_inventory548'](self.libs[True],'metal')[0])
  with self.assertRaises(ValueError):D['resolve_metal549'](self.libs[True],ID)
 def test_boot_mismatch_and_unavailable(self):
  for new in ('',ID.replace('12345678','22345678'),'wrong'):
   with patch.dict(os.environ,{'AVS_TEST_METAL_ID':new}),self.assertRaises(ValueError):D['resolve_metal549'](self.libs[False],ID)
  for invalid in ('metal0','00000000-0000-0000-0000-000000000000:0000000000000001',ID[:-16]+'0'*16):
   with self.assertRaises(ValueError):D['resolve_metal549'](self.libs[False],invalid)
 def test_generate_and_discard_changed_identity(self):
  out=self.p/'image.png';out.unlink(missing_ok=True)
  self.assertEqual(D['generate'](self.libs[False],self.model,self.req(),out,threading.Event(),'metal',metal_boot_id=ID),'Metal0');D['png_check'](out,256,256);out.unlink()
  with patch.dict(G,{'resolve_metal549':Mock(side_effect=['Metal0',ValueError('OS restarted')])}),self.assertRaises(ValueError):D['generate'](self.libs[False],self.model,self.req(),out,threading.Event(),'metal',metal_boot_id=ID)
  self.assertFalse(out.exists())
 def test_route_and_wrong_backend(self):
  with tempfile.TemporaryDirectory() as t:
   p=pathlib.Path(t);(p/'model.json').write_text('{}');(p/'video-model.json').write_text('{}');calls=[]
   with patch.dict(G,{'runtime':lambda *_:self.libs[False],'validate':lambda x:{'file':'test'},'verify_model':lambda *_:self.model,'generate':lambda *a,**kw:calls.append(kw)}):
    for backend,mode,extra,valid in [('metal','generate',{},True),('vulkan','generate',{},False),('metal','generate-video',{},False),('metal','generate',{'graphics_device546':'Metal0'},False)]:
     (p/'request.json').write_text(json.dumps(self.req()|{'metal_boot_id549':ID}|extra))
     if valid:D['main'](p,'osx-arm64',p,p,mode,threading.Event(),backend)
     else:
      with self.assertRaises(ValueError):D['main'](p,'osx-arm64',p,p,mode,threading.Event(),backend)
   self.assertEqual(calls,[{'video':False,'metal_boot_id':ID}])
 def test_build_wiring(self):
  self.assertTrue(D['profile_revision']('osx-arm64','metal').endswith('identity549'));self.assertIn('AvsMetalIdentity549.mm',(A/'CMakeLists.txt').read_text());self.assertIn('diffusion/AvsMetalIdentity549.mm',(ROOT/'Flutter/lib/environment_diffusion.dart').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
