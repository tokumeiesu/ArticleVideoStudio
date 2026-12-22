import ctypes, hashlib, importlib.util, io, json, os, pathlib, runpy, shutil, stat, subprocess, tempfile, threading, unittest, zipfile
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
T=runpy.run_path(str(ROOT/'Tests/environment281_teto_preparation.py'))
M=T['m'];BASE=T['BASE']
D=runpy.run_path(str(ROOT/'Flutter/assets/environment/diffusion_job.py'));G=D['generate'].__globals__
class Extraction(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=pathlib.Path(self.tmp.name);self.bank=self.root/'bank.zip';self.tree=self.root/'tree';self.tree.mkdir();self.make(BASE|{'bank/skip.exe':b'ignored'})
 def make(self,entries):
  with zipfile.ZipFile(self.bank,'w') as z:
   for k,v in entries.items():z.writestr(k,v)
 def test_extract_and_reverify(self):
  a=M.inspect_bank(self.bank,self.tree);self.assertEqual(a,M.inspect_bank(self.bank,self.tree,True));self.assertEqual((self.tree/'bank/あ.wav').read_bytes(),BASE['bank/あ.wav']);self.assertFalse((self.tree/'bank/skip.exe').exists());self.assertEqual(a['files'],3)
 def test_corrupt_content_detected_and_rebuilt(self):
  M.inspect_bank(self.bank,self.tree);p=self.tree/'bank/あ.wav';p.write_bytes(b'x'*p.stat().st_size)
  with self.assertRaises(ValueError):M.inspect_bank(self.bank,self.tree,True)
  rebuilt=self.root/'rebuilt';rebuilt.mkdir();M.inspect_bank(self.bank,rebuilt);M.inspect_bank(self.bank,rebuilt,True);self.assertEqual(p.read_bytes(),b'x'*p.stat().st_size)
 def test_reject_extra_and_links(self):
  M.inspect_bank(self.bank,self.tree);extra=self.tree/'unexpected';extra.write_bytes(b'x')
  with self.assertRaises(ValueError):M.inspect_bank(self.bank,self.tree,True)
  extra.unlink();extra.symlink_to(self.root)
  with self.assertRaises(ValueError):M.inspect_bank(self.bank,self.tree,True)
 def test_never_overwrite_destination(self):
  marker=self.tree/'existing';marker.write_bytes(b'preserve')
  with self.assertRaises(ValueError):M.inspect_bank(self.bank,self.tree)
  self.assertEqual(marker.read_bytes(),b'preserve')
 def test_traversal_and_file_directory_collision(self):
  for entries in (BASE|{'../outside.wav':BASE['bank/あ.wav']},BASE|{'bank/あ.wav/x.wav':BASE['bank/あ.wav']}):
   with tempfile.TemporaryDirectory() as t:
    self.make(entries)
    with self.assertRaises((ValueError,OSError)):M.inspect_bank(self.bank,pathlib.Path(t))
  self.assertFalse((self.root/'outside.wav').exists())
 def test_dispatch(self):
  for op in ('extract','verify_tree'):
   reply=json.loads(M.dispatch(json.dumps({'op':op,'path':str(self.bank),'destination':str(self.tree)})));self.assertTrue(reply['ok'],reply)
  self.assertFalse(json.loads(M.dispatch(json.dumps({'op':'verify_tree','path':str(self.bank),'destination':str(self.root)})))['ok'])
class GPU(unittest.TestCase):
 def test_profile_revisions(self):
  self.assertEqual(D['profile_revision']('linux-x64','cpu'),D['RUNTIME_REVISION']);self.assertTrue(D['profile_revision']('linux-arm64','vulkan').endswith('-graph539-proof-vulkan-image540-inventory546-identity548'));self.assertTrue(D['profile_revision']('osx-arm64','metal').endswith('-graph539-proof-metal-image540-inventory546-identity549'))
  for rid,backend in [('linux-x64','metal'),('osx-x64','vulkan'),('android-arm64','vulkan'),('linux-x64','auto')]:
   with self.assertRaises(ValueError):D['profile_revision'](rid,backend)
 def test_no_fallback(self):
  class Native:
   def avs_diffusion_e11_backend(self,policy,out,n):out.value=b'cpu';return 0
  self.assertEqual(D['select_backend'](Native(),'cpu'),b'cpu')
  for b in ('metal','vulkan'):
   with self.assertRaises(ValueError):D['select_backend'](Native(),b)
 def test_gpu_inference_fixture_routed_to_native(self):
  # Reuse 265's compiled native bridge fixture, but require GPU in the sd context.
  F=runpy.run_path(str(ROOT/'Tests/environment537_gpu_completion.py'));header=F['HEADER'].replace('auto c=p->model_path&&*p->model_path?new sd_ctx_t():nullptr;', 'auto c=p->model_path&&*p->model_path&&(!strcmp(p->backend,"Vulkan0")||!strcmp(p->backend,"Metal0"))&&!strcmp(p->backend,p->params_backend)?new sd_ctx_t():nullptr;')
  with tempfile.TemporaryDirectory() as td:
   t=pathlib.Path(td);src=t/'sd';(src/'include').mkdir(parents=True);(src/'include/stable-diffusion.h').write_text(header);(src/'ggml/include').mkdir(parents=True);(src/'ggml/include/ggml.h').write_text(F['GGML']);(src/'ggml/include/ggml-backend.h').write_text('#include "ggml.h"\n');(src/'src/core').mkdir(parents=True);fixture=runpy.run_path(str(ROOT/'Tests/environment539_scheduler_proof.py'));(src/'src/core/ggml_runner.cpp').write_text(fixture['CPP'].replace('OLD_BLOCK',fixture['OLD']));cmake=ROOT/'Flutter/assets/environment/diffusion';(src/'CMakeLists.txt').write_text('file(GLOB runner src/core/*.cpp)\nadd_library(stable-diffusion STATIC ${runner})\ntarget_include_directories(stable-diffusion PRIVATE ggml/include "'+cmake.as_posix()+'")\nadd_library(ggml-vulkan INTERFACE)\n');build=t/'build'
   subprocess.run(['cmake','-S',str(cmake),'-B',str(build),'-DAVS_SD_SOURCE='+str(src),'-DAVS_DIFFUSION_VULKAN=ON'],check=True,stdout=subprocess.DEVNULL,timeout=60);subprocess.run(['cmake','--build',str(build),'--target','avs_diffusion','--parallel','2'],check=True,stdout=subprocess.DEVNULL,timeout=90)
   lib=build/D['library_name']('linux-x64');model=t/'fixture.safetensors';model.write_bytes(b'fixture');request=dict(prompt='sample',negative='',width=256,height=256,steps=1,seed=42)
   with patch.dict(G,{'available_memory':lambda:32*1024**3}):
    for b in ('vulkan','metal'):
     out=t/(b+'.png');D['generate'](lib,model,request,out,threading.Event(),b);D['png_check'](out,256,256)
    with self.assertRaises(RuntimeError):D['generate'](lib,model,request,t/'cpu.png',threading.Event(),'cpu')
   # On Linux a Metal build must be refused, not silently compiled as CPU.
   result=subprocess.run(['cmake','-S',str(cmake),'-B',str(t/'bad'),'-DAVS_SD_SOURCE='+str(src),'-DAVS_DIFFUSION_METAL=ON'],capture_output=True,text=True,timeout=60);self.assertNotEqual(result.returncode,0);self.assertIn('Metal requires Apple SDK',result.stderr)
 def test_wiring(self):
  d=(ROOT/'Flutter/lib/environment_diffusion.dart').read_text();s=(ROOT/'Flutter/lib/environment_setup.dart').read_text();b=(ROOT/'Flutter/lib/bundled_teto_preparation.dart').read_text();e=(ROOT/'Flutter/lib/environment_tasks.dart').read_text()
  self.assertIn('requestedBackend:diffusionGpuBackend',s);self.assertIn("requestedBackend:'cpu'",s);self.assertIn('await _select(backend,runner.check)',d);self.assertIn('mode,backend]',d);self.assertIn('resolveDiffusionVulkan',d);self.assertIn('await backup.rename(tree.path)',b);self.assertIn('await _tree(archive,staging,cancel,verify:true)',b);self.assertIn('retrySetupTransfer(()=>_downloadOnce',b);self.assertIn('attempt >= 2',(ROOT/'Flutter/lib/environment_transfer_recovery.dart').read_text());self.assertIn('if(_cancelRequested||result==null)',e)
if __name__=='__main__':unittest.main(verbosity=2)
