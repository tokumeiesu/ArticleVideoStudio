"""Compile both real desktop worker entry points with controlled fake Metal APIs.
No physical Metal device, actual Apple SDK, upstream build or real model claim.
"""
import hashlib,json,os,pathlib,runpy,shutil,subprocess,tempfile,threading,unittest,wave
from unittest.mock import patch
from environment538_desktop_llama_proof import HEADER as LLAMA_HEADER
from environment530_whisper_gpu import HEADER as WHISPER_HEADER,FAKE
ROOT=pathlib.Path(__file__).resolve().parents[1];A=ROOT/'Flutter/assets/environment'
L=runpy.run_path(str(A/'llama_desktop538.py'));W=runpy.run_path(str(A/'whisper_desktop531.py'));M=L['M']
ID='00000000-0000-0000-0000-000000000001:0000000000000002';OTHER='00000000-0000-0000-0000-000000000003:0000000000000002'
REQUEST={'messages':[{'role':'system','content':'system instruction'},{'role':'user','content':'hello'}],'max_tokens':32}
@unittest.skipIf(os.name=='nt','POSIX fixture compiler')
class MetalWorker(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.addClassCleanup(cls.tmp.cleanup);cls.p=pathlib.Path(cls.tmp.name)
  native=cls.p/'metal.cpp';native.write_text('''#include <cstdlib>\n#include <string>\nstd::string avs_metal_boot_identity549(){static int calls=0;++calls;const char* id=std::getenv("AVS_TEST_METAL_ID");if(std::getenv("AVS_TEST_METAL_CHANGE")&&calls>1)return "changed";return id?id:"";}''')
  d=cls.p/'llama';d.mkdir();cls.llama=d/'avs-llama-proof'
  # Model and GPU APIs are those exercised by the existing desktop proof fixture.
  h=LLAMA_HEADER.replace('||strcmp(m[0].content,"system instruction")','').replace('return gpu_mode==2?"wrong":d->name;','return gpu_mode==2?"wrong":(std::getenv("AVS_TEST_MULTI_METAL")&&d==&vulkan?"Metal":d->name);')
  (d/'llama.h').write_text(h);(d/'ggml-backend.h').write_text('#include "llama.h"\n')
  subprocess.run(['c++','-std=c++17','-pthread','-DAVS_LLAMA_GPU529="metal"','-DAVS_DESKTOP_DEVICE544=1','-DAVS_METAL_WORKER553=1','-DAVS_METAL_WORKER553_IGPU=1','-I'+str(d),str(A/'llama_proof/AvsAiE10.cpp'),str(A/'llama_proof/worker.cpp'),str(native),'-o',str(cls.llama)],check=True,timeout=45)
  d=cls.p/'whisper';d.mkdir();cls.whisper=d/'avs-whisper-gpu';(d/'whisper.h').write_text(WHISPER_HEADER)
  fake=FAKE.split('extern "C" int avs_whisper_e10d_abi()',1)[0].replace('gpu{1,"Vulkan"}','gpu{1,"Metal"}').replace('return d->name;', 'return std::getenv("AVS_TEST_MULTI_METAL")&&d==&other?"Metal":d->name;')
  (d/'fixture.cpp').write_text('#include "whisper.h"\n#include <cstring>\n#include <cstdlib>\n'+fake+'\n#include "AvsWhisperProof530.inc"\n')
  (d/'ggml-backend.h').write_text('''#pragma once\n#include <cstddef>\nstruct Dev{int type;const char* name;};\nconstexpr int GGML_BACKEND_DEVICE_TYPE_GPU=1;\nsize_t ggml_backend_dev_count();Dev* ggml_backend_dev_get(size_t);int ggml_backend_dev_type(Dev*);Dev* ggml_backend_dev_backend_reg(Dev*);const char* ggml_backend_reg_name(Dev*);\n''')
  subprocess.run(['c++','-std=c++17','-pthread','-DAVS_WHISPER_GPU530="metal"','-DAVS_DESKTOP_DEVICE544=1','-DAVS_METAL_WORKER553=1','-I'+str(d),'-I'+str(A/'whisper'),str(d/'fixture.cpp'),*[str(A/'whisper'/n) for n in ('worker.cpp','AvsWhisperJob272.cpp','AvsWhisperGpu530.cpp')],str(native),'-o',str(cls.whisper)],check=True,timeout=45)
 def job(self):
  d=tempfile.TemporaryDirectory(dir=self.p);self.addCleanup(d.cleanup);p=pathlib.Path(d.name)
  with wave.open(str(p/'audio.wav'),'wb') as f:f.setparams((1,2,16000,0,'NONE','not compressed'));f.writeframes(bytes(32000))
  return p
 def call(self,engine,j,selector,**kw):
  if engine=='llama':return L['infer'](self.llama,j/'model',REQUEST,j,threading.Event(),metal_identity=selector,**kw)
  return W['infer'](self.whisper,j/'model',j/'audio.wav',j,threading.Event(),metal_identity=selector,**kw)
 def test_selector_validation(self):
  self.assertEqual(M['gpu_selection553']('metal','metal:select',setup=True),(-1,None,'select',None))
  self.assertEqual(M['gpu_selection553']('metal','metal:'+ID),(-1,None,ID,None))
  for backend,val in [('metal','metal:select'),('metal','metal:invalid'),('vulkan','metal:'+ID),('metal','metal:'+ID+'\n')]:
   with self.assertRaises(ValueError):M['gpu_selection553'](backend,val)
  with self.assertRaises(ValueError):M['gpu_env553'](1,None,ID)
  with patch.dict(os.environ,{'AVS_METAL_IDENTITY553':'bad'}):self.assertNotIn('AVS_METAL_IDENTITY553',M['gpu_env553'](-1))
 def test_native_setup_and_restore_both(self):
  for engine in ('llama','whisper'):
   with self.subTest(engine=engine),patch.dict(os.environ,{'AVS_TEST_METAL_ID':ID}):
    j=self.job();self.call(engine,j,'select');saved=(j/'metal-identity553.txt').read_text();self.assertEqual(saved,ID)
    j=self.job();self.call(engine,j,saved);self.assertFalse((j/'metal-identity553.txt').exists())
 def test_changed_boot_rejects_before_inference(self):
  for engine in ('llama','whisper'):
   j=self.job()
   with self.subTest(engine=engine),patch.dict(os.environ,{'AVS_TEST_METAL_ID':OTHER}),self.assertRaises(RuntimeError):self.call(engine,j,ID)
   self.assertFalse((j/'proof-text').exists());self.assertFalse((j/'gpu-result.json').exists());self.assertFalse((j/'metal-identity553.txt').exists())
 def test_changed_during_inference_and_ambiguous_gpu_reject(self):
  for engine in ('llama','whisper'):
   for extra in ('AVS_TEST_METAL_CHANGE','AVS_TEST_MULTI_METAL'):
    j=self.job()
    with self.subTest(engine=engine,extra=extra),patch.dict(os.environ,{'AVS_TEST_METAL_ID':ID,extra:'1'}),self.assertRaises(RuntimeError):self.call(engine,j,'select')
    self.assertFalse((j/'proof-text').exists());self.assertFalse((j/'gpu-result.json').exists());self.assertFalse((j/'metal-identity553.txt').exists())
 def test_unavailable_and_stale_receipt(self):
  for engine in ('llama','whisper'):
   j=self.job()
   with patch.dict(os.environ,{'AVS_TEST_METAL_ID':''}),self.assertRaises(RuntimeError):self.call(engine,j,'select')
   j=self.job();p=j/'metal-identity553.txt';p.write_text(ID)
   with self.assertRaises(ValueError):self.call(engine,j,'select')
   self.assertEqual(p.read_text(),ID)
 def test_jobs_persist_only_verified_receipt(self):
  # Run setup and generation through the same Python entry points as Flutter.
  d=self.job();root=d/'osx-arm64';root.mkdir();models=d/'models';models.mkdir();data=b'GGUF'+bytes(40);sha=hashlib.sha256(data).hexdigest();(models/(sha+'.gguf')).write_bytes(data);(root/'llm-model.json').write_text(json.dumps({'source':'local','file':'own.gguf','size':len(data),'sha':sha}))
  target,identity,exe=L['profile'](root,'osx-arm64','metal');stage=d/'stage';stage.mkdir();shutil.copy2(self.llama,stage/exe);L['M']['publish'](stage,target,identity,stage/exe)
  job=self.job();runner=runpy.run_path(str(A/'llama_job.py'))
  with patch.dict(os.environ,{'AVS_TEST_METAL_ID':ID}):
   runner['run'](root,'osx-arm64',models,job,'accelerator-proof538-metal',threading.Event(),'metal:select');saved='metal:'+(job/'metal-identity553.txt').read_text();self.assertEqual(saved,'metal:'+ID)
   job=self.job();(job/'request.json').write_text(json.dumps(REQUEST));runner['run'](root,'osx-arm64',models,job,'generate-proof547-metal',threading.Event(),saved);self.assertTrue((job/'result.json').is_file())
  j=self.job();(j/'request.json').write_text(json.dumps(REQUEST))
  with patch.dict(os.environ,{'AVS_TEST_METAL_ID':OTHER}),self.assertRaises(RuntimeError):runner['run'](root,'osx-arm64',models,j,'generate-proof547-metal',threading.Event(),saved)
  self.assertFalse((j/'result.json').exists())
  model=models/'own.bin';model.write_bytes(b'fixture');name='local:'+json.dumps({'path':str(model),'size':7,'sha256':hashlib.sha256(b'fixture').hexdigest()});target,identity,exe=W['profile'](root,'osx-arm64','metal');stage=d/'stage2';stage.mkdir();shutil.copy2(self.whisper,stage/exe);W['M']['publish'](stage,target,identity,stage/exe)
  runner=runpy.run_path(str(A/'whisper_job.py'));job=self.job()
  with patch.dict(os.environ,{'AVS_TEST_METAL_ID':ID}):
   runner['run'](root,'osx-arm64',models,name,job,'setup',threading.Event(),'metal','metal:select');saved='metal:'+(job/'metal-identity553.txt').read_text();self.assertEqual(saved,'metal:'+ID)
   job=self.job();runner['run'](root,'osx-arm64',models,name,job,'transcribe',threading.Event(),'metal',saved);self.assertTrue((job/'transcript.json').is_file())
   job=self.job();runner['run'](root,'osx-arm64',models,name,job,'setup',threading.Event(),'metal',saved);self.assertEqual((job/'metal-identity553.txt').read_text(),ID)
  job=self.job()
  with patch.dict(os.environ,{'AVS_TEST_METAL_ID':OTHER}),self.assertRaises(RuntimeError):runner['run'](root,'osx-arm64',models,name,job,'transcribe',threading.Event(),'metal',saved)
  self.assertFalse((job/'transcript.json').exists())
 def test_native_source_reuse(self):
  self.assertEqual((A/'gpu_identity553/AvsMetalIdentity549.mm').read_bytes(),(A/'diffusion/AvsMetalIdentity549.mm').read_bytes())
if __name__=='__main__':unittest.main(verbosity=2)
