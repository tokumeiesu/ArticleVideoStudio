"""Real desktop executable and Python node integration against pinned-API fake GPU tensors."""
import hashlib,json,os,runpy,subprocess,sys,tempfile,threading,time,unittest,shutil
from pathlib import Path
from environment529_mobile_gpu_llama import GPU_HEADER
ROOT=Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/environment';BRIDGE=ASSETS.parent/'embedded_python';P=runpy.run_path(str(ASSETS/'llama_desktop538.py'));N=runpy.run_path(str(BRIDGE/'comfy_llama534.py'));J=runpy.run_path(str(ASSETS/'llama_job.py'))
HEADER=GPU_HEADER.replace('inline int gpu_mode=1,observed=1;', '''inline int gpu_mode=1,observed=[](){const char* p=std::getenv("AVS_TEST_OBSERVED");return p?std::atoi(p):1;}();''').replace('#pragma once','#pragma once\n#include <cstdlib>')
# Inspect the actual allocation tier and exercise output beyond the old 512-token ceiling.
HEADER=HEADER.replace('if(p.n_ctx!=4096||p.n_threads!=4)', 'if(p.n_ctx!=(std::getenv("AVS_TEST_CONTEXT")?std::atoi(std::getenv("AVS_TEST_CONTEXT")):4096)||p.n_threads!=4)').replace('return t>=3;', 'return t>=(std::getenv("AVS_TEST_EOG")?std::atoi(std::getenv("AVS_TEST_EOG")):3);').replace('const char* s=t==1?', 'if(std::getenv("AVS_TEST_EOG")){p[0]=97;return 1;}const char* s=t==1?')
@unittest.skipIf(os.name=='nt','POSIX fixture compiler')
class Proof(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.home=Path(cls.tmp.name);(cls.home/'llama.h').write_text(HEADER);cls.exe=cls.home/'avs-llama-proof'
  subprocess.run(['c++','-std=c++17','-pthread','-DAVS_LLAMA_GPU529="vulkan"','-I'+str(cls.home),str(ASSETS/'llama_proof/AvsAiE10.cpp'),str(ASSETS/'llama_proof/worker.cpp'),'-o',str(cls.exe)],check=True,timeout=45)
 @classmethod
 def tearDownClass(cls):cls.tmp.cleanup()
 def setUp(self):
  t=tempfile.TemporaryDirectory(dir=self.home);self.addCleanup(t.cleanup);self.dir=Path(t.name);self.job=self.dir/'job';self.job.mkdir();self.model=self.dir/'model.gguf';self.model.write_bytes(b'GGUF'+bytes(40));self.request={'messages':[{'role':'system','content':'system instruction'},{'role':'user','content':'hello'}],'max_tokens':32};self.stop=threading.Event()
 def infer(self,**kw):return P['infer'](self.exe,self.model,self.request,self.job,self.stop,**kw)
 def test_completed(self):self.assertEqual(self.infer()['choices'][0]['message']['content'],'あ');self.assertFalse((self.job/'proof-text').exists());self.assertFalse((self.job/'proof-owner').exists())
 def test_wrong_or_missing_completion(self):
  from unittest.mock import patch
  for mode in ('0','2','3','4'):
   with self.subTest(mode=mode),patch.dict(os.environ,{'AVS_TEST_OBSERVED':mode}):
    self.job=self.dir/('job'+mode);self.job.mkdir();self.assertRaises(RuntimeError,self.infer);self.assertFalse((self.job/'proof-text').exists())
 def test_limit_and_cancellation(self):
  self.request['max_tokens']=4097;self.assertRaises(ValueError,self.infer);self.request['max_tokens']=32;self.stop.set();self.assertRaises(RuntimeError,self.infer)
 def test_adaptive_context550(self):
  from unittest.mock import patch
  for n,limit,tier in [(5,32,4096),(5000,32,8192),(12000,4096,16384),(12288,4096,16384)]:
   with self.subTest(n=n,limit=limit),patch.dict(os.environ,{'AVS_TEST_CONTEXT':str(tier)}):
    self.job=self.dir/('tier'+str(n));self.job.mkdir();self.request['messages'][1]['content']='a'*n;self.request['max_tokens']=limit
    self.assertEqual(self.infer()['choices'][0]['message']['content'],'あ')
  self.job=self.dir/'over';self.job.mkdir();self.request['messages'][1]['content']='a'*12289
  self.assertRaises(RuntimeError,self.infer);self.assertFalse((self.job/'proof-text').exists());self.assertIn('context exceeded',(self.job/'proof.log').read_text())
 def test_long_generation550(self):
  from unittest.mock import patch
  for limit,eog,tier in [(700,601,4096),(4096,4096,8192),(4096,4097,8192)]:
   with self.subTest(limit=limit,eog=eog),patch.dict(os.environ,{'AVS_TEST_CONTEXT':str(tier),'AVS_TEST_EOG':str(eog)}):
    self.job=self.dir/('long'+str(eog));self.job.mkdir();self.request['max_tokens']=limit
    if eog>limit:self.assertRaises(RuntimeError,self.infer)
    else:self.assertEqual(self.infer()['choices'][0]['message']['content'],'a'*(eog-1))
    self.assertFalse((self.job/'proof-text').exists())
 def test_long_prompt_byte_guard550(self):
  self.request['messages'][1]['content']='あ'*90000
  self.assertRaises(ValueError,self.infer);self.assertFalse((self.job/'proof-system').exists())
 def test_profile_and_node_receipt(self):
  ai=self.dir/'ai';root=ai/'llama/linux-x64';root.mkdir(parents=True);models=ai/'models/llama';models.mkdir(parents=True);sha=hashlib.sha256(self.model.read_bytes()).hexdigest();m={'source':'local','file':'test.gguf','sha':sha,'size':self.model.stat().st_size};shutil.copy2(self.model,models/(sha+'.gguf'));(root/'llm-model.json').write_text(json.dumps(m))
  target,ident,name=P['profile'](root,'linux-x64','vulkan');target.mkdir();exe=target/name;shutil.copy2(self.exe,exe);digest=P['M']['digest'](exe);(target/'.avs-receipt.json').write_text(json.dumps({'archive_sha256':ident,'server':name,'files':{name:digest}}))
  self.assertRaises(ValueError,P['admission'],root,'linux-x64','vulkan',sha)
  (root/'proof538-vulkan.json').write_text(json.dumps({'identity':ident,'model_sha':sha,'executable_sha':digest}));self.assertEqual(P['admission'](root,'linux-x64','vulkan',sha),exe)
  assets=self.dir/'assets';shutil.copytree(ASSETS,assets);shutil.copy2(BRIDGE/'comfy_llama534.py',assets);shutil.copy2(BRIDGE/'comfy_diffusion533.py',assets)
  beat=self.dir/'beat';beat.touch();(self.job/'request.json').write_text(json.dumps(self.request));N['execute534'](ai,'linux-x64',assets,self.job,beat,'vulkan-proof538',self.stop)
  text,receipt=N['result534'](J,self.job,m,'vulkan-proof538');self.assertEqual(text,'あ');self.assertTrue(json.loads(receipt)['gpu_graph_completion538']);self.assertFalse(json.loads(receipt)['gpu_kernel_proof'])
  self.assertRaises(ValueError,P['admission'],root,'linux-x64','vulkan','0'*64);exe.write_bytes(b'bad');self.assertRaises(ValueError,P['admission'],root,'linux-x64','vulkan',sha)
 def test_supported_and_asset_sync(self):
  self.assertTrue(P['allowed']('osx-arm64','metal'));self.assertTrue(P['allowed']('linux-arm64','vulkan'));self.assertFalse(P['allowed']('linux-arm64','cuda'));self.assertFalse(P['allowed']('win-x64','cpu'))
  self.assertEqual((ROOT/'Core/native_llama/AvsAiE10.cpp').read_bytes(),(ASSETS/'llama_proof/AvsAiE10.cpp').read_bytes())
if __name__=='__main__':unittest.main(verbosity=2)
