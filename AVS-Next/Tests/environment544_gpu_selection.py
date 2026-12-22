"""Real child processes with two mock GPUs; not a physical GPU or model test."""
import os,runpy,subprocess,tempfile,threading,unittest,wave,json,hashlib,shutil
from pathlib import Path
from unittest.mock import patch
from environment538_desktop_llama_proof import HEADER as LHEADER
from environment530_whisper_gpu import HEADER as WHEADER,FAKE
ROOT=Path(__file__).resolve().parents[1]; A=ROOT/'Flutter/assets/environment'; B=A.parent/'embedded_python'
L=runpy.run_path(str(A/'llama_desktop538.py')); W=runpy.run_path(str(A/'whisper_desktop531.py')); N=runpy.run_path(str(B/'comfy_llama534.py')); M=L['M']
# Require exact selected mock GPU; selecting the first despite a request fails.
LH=LHEADER.replace('strcmp(m[0].content,"system instruction")','(strcmp(m[0].content,"system instruction")&&strcmp(m[0].content,"Answer briefly."))').replace('vulkan{1,"Vulkan"};','vulkan{1,"Vulkan"},vulkan2{1,"Vulkan"};').replace('dev_count(){return 3;}','dev_count(){return 4;}').replace('i==1?&metal:&vulkan;','i==1?&metal:i==2?&vulkan:&vulkan2;').replace('chosen=p.devices[0];','chosen=p.devices[0];if(std::getenv("AVS_TEST_SECOND")&&chosen!=&vulkan2)return nullptr;').replace('observed?chosen:&cpu','observed==5?&vulkan:observed?chosen:&cpu')
WF=FAKE.split('extern "C" int avs_whisper_e10d_abi()',1)[0].replace('gpu{1,"Vulkan"};','gpu{1,"Vulkan"},gpu2{1,"Vulkan"};').replace('missing?2:3','missing?2:4').replace('i==1?&other:&gpu;','i==1?&other:i==2?&gpu:&gpu2;').replace('seen_ordinal=c.gpu_device;','seen_ordinal=c.gpu_device;if(std::getenv("AVS_TEST_SECOND")&&seen_ordinal!=2)return nullptr;').replace('mode==1?&other:&gpu','mode==1?&other:seen_ordinal==2?&gpu2:&gpu').replace('c->mode==2?&cpu:&gpu','c->mode==2?&cpu:std::getenv("AVS_TEST_WRONG_GPU")?&gpu:c->state->backends[0]')
@unittest.skipIf(os.name=='nt','POSIX fixture compiler')
class Selection(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.d=Path(cls.tmp.name);cls.ll=cls.d/'ll';cls.wh=cls.d/'wh'
  (cls.d/'llama.h').write_text(LH);(cls.d/'whisper.h').write_text(WHEADER);(cls.d/'fixture.cpp').write_text('#include "whisper.h"\n#include <cstring>\n#include <cstdlib>\n'+WF+'\n#include "AvsWhisperProof530.inc"\n')
  c=['c++','-std=c++17','-pthread','-DAVS_DESKTOP_DEVICE544=1','-I'+str(cls.d)]
  subprocess.run(c+['-DAVS_LLAMA_GPU529="vulkan"',str(A/'llama_proof/AvsAiE10.cpp'),str(A/'llama_proof/worker.cpp'),'-o',str(cls.ll)],check=True,timeout=45)
  subprocess.run(c+['-DAVS_WHISPER_GPU530="vulkan"','-I'+str(A/'whisper'),str(cls.d/'fixture.cpp'),*[str(A/'whisper'/n) for n in ('worker.cpp','AvsWhisperJob272.cpp','AvsWhisperGpu530.cpp')],'-o',str(cls.wh)],check=True,timeout=45)
 @classmethod
 def tearDownClass(cls):cls.tmp.cleanup()
 def job(self):
  t=tempfile.TemporaryDirectory(dir=self.d);self.addCleanup(t.cleanup);return Path(t.name)
 def llm(self,index):
  job=self.job();return L['infer'](self.ll,job/'model',{'messages':[{'role':'system','content':'system instruction'},{'role':'user','content':'hello'}],'max_tokens':32},job,threading.Event(),device_index=index)
 def whisper(self,index):
  job=self.job();wav=job/'audio.wav'
  with wave.open(str(wav),'wb') as f:f.setparams((1,2,16000,0,'NONE','not compressed'));f.writeframes(bytes(32000))
  return W['infer'](self.wh,job/'model',wav,job,threading.Event(),device_index=index)
 def test_second_gpu(self):
  with patch.dict(os.environ,{'AVS_TEST_SECOND':'1'}):
   self.assertEqual(self.llm(1)['choices'][0]['message']['content'],'あ')
   self.assertEqual(self.whisper(1)['segments'][0]['text'],'GPU fixture')
   for call in (self.llm,self.whisper):self.assertRaises(RuntimeError,call,0)
 def test_missing_and_wrong_gpu(self):
  for call in (self.llm,self.whisper):self.assertRaises(RuntimeError,call,2)
  with patch.dict(os.environ,{'AVS_TEST_OBSERVED':'5'}):self.assertRaises(RuntimeError,self.llm,1)
  with patch.dict(os.environ,{'AVS_TEST_WRONG_GPU':'1'}):self.assertRaises(RuntimeError,self.whisper,1)
 def test_default_does_not_inherit_env(self):
  with patch.dict(os.environ,{'AVS_GPU_ORDINAL544':'63'}):
   self.llm(-1);self.whisper(-1)
  self.assertEqual(M['gpu_env544'](1,{'AVS_GPU_ORDINAL544':'99','PATH':'p'}),{'AVS_GPU_ORDINAL544':'1','PATH':'p'})
  for value in (True,None,'1',-2,64):self.assertRaises(ValueError,M['gpu_env544'],value)
 def test_normal_whisper_route547(self):
  job=self.job();root=job/'runtime';root.mkdir();models=job/'models';models.mkdir();model=models/'own.bin';model.write_bytes(b'fixture');name='local:'+json.dumps({'path':str(model),'size':7,'sha256':hashlib.sha256(b'fixture').hexdigest()})
  target,ident,exe_name=W['profile'](root,'linux-x64','vulkan');stage=job/'stage';stage.mkdir();exe=stage/exe_name;shutil.copy2(self.wh,exe);W['M']['publish'](stage,target,ident,exe)
  worker=runpy.run_path(str(A/'whisper_job.py'));probe=job/'probe';probe.mkdir();audio=job/'audio';audio.mkdir()
  with wave.open(str(audio/'audio.wav'),'wb') as f:f.setparams((1,2,16000,0,'NONE','not compressed'));f.writeframes(bytes(32000))
  with patch.dict(os.environ,{'AVS_TEST_SECOND':'1'}):
   worker['run'](root,'linux-x64',models,name,probe,'setup',threading.Event(),'vulkan',1)
   worker['run'](root,'linux-x64',models,name,audio,'transcribe',threading.Event(),'vulkan',1)
   self.assertEqual(json.loads((audio/'transcript.json').read_text())['segments'][0]['text'],'GPU fixture')
   (audio/'transcript.json').unlink();self.assertRaises(RuntimeError,worker['run'],root,'linux-x64',models,name,audio,'transcribe',threading.Event(),'vulkan',0)
   self.assertFalse((audio/'transcript.json').exists())
  for value in (True,64,-2):self.assertRaises(ValueError,worker['run'],root,'linux-x64',models,name,audio,'transcribe',threading.Event(),'vulkan',value)
  self.assertRaises(ValueError,worker['run'],root,'linux-x64',models,name,audio,'transcribe',threading.Event(),'cpu',1)
 def test_normal_llm_route547(self):
  job=self.job();root=job/'linux-x64';root.mkdir();models=job/'models';models.mkdir();data=b'GGUF'+bytes(40);sha=hashlib.sha256(data).hexdigest();(models/(sha+'.gguf')).write_bytes(data);m={'source':'local','file':'own.gguf','size':len(data),'sha':sha};(root/'llm-model.json').write_text(json.dumps(m))
  target,ident,exe_name=L['profile'](root,'linux-x64','vulkan');stage=job/'stage';stage.mkdir();exe=stage/exe_name;shutil.copy2(self.ll,exe);L['M']['publish'](stage,target,ident,exe)
  worker=runpy.run_path(str(A/'llama_job.py'));probe=job/'probe';probe.mkdir();request={'messages':[{'role':'system','content':'system instruction'},{'role':'user','content':'hello'}],'max_tokens':32}
  def task():
   j=self.job();(j/'request.json').write_text(json.dumps(request));return j
  with patch.dict(os.environ,{'AVS_TEST_SECOND':'1'}):
   j=task();self.assertRaises(ValueError,worker['run'],root,'linux-x64',models,j,'generate-proof547-vulkan',threading.Event(),1);self.assertFalse((j/'result.json').exists())
   worker['run'](root,'linux-x64',models,probe,'accelerator-proof538-vulkan',threading.Event(),1)
   j=task();worker['run'](root,'linux-x64',models,j,'generate-proof547-vulkan',threading.Event(),1);self.assertEqual(json.loads((j/'result.json').read_text())['choices'][0]['message']['content'],'あ')
   j=task();self.assertRaises(RuntimeError,worker['run'],root,'linux-x64',models,j,'generate-proof547-vulkan',threading.Event(),0);self.assertFalse((j/'result.json').exists())
   request['max_tokens']=700;j=task();worker['run'](root,'linux-x64',models,j,'generate-proof547-vulkan',threading.Event(),1);self.assertEqual(json.loads((j/'result.json').read_text())['choices'][0]['message']['content'],'あ')
   request['max_tokens']=4097;j=task();self.assertRaises(ValueError,worker['run'],root,'linux-x64',models,j,'generate-proof547-vulkan',threading.Event(),1);self.assertFalse((j/'result.json').exists())
  self.assertRaises(ValueError,worker['run'],root,'linux-x64',models,task(),'generate',threading.Event(),1)
 def test_inventory_is_not_memory_rank(self):
  for backend,prefix in [('cuda','CUDA'),('vulkan','Vulkan')]:
   j={'L':{'gpu_probe':lambda *_:[(prefix+'1','second',400),(prefix+'0','first',100)]}}
   self.assertEqual(N['device534'](j,None,backend),prefix+'1')
   self.assertEqual(N['device534'](j,None,backend,0),prefix+'0')
   self.assertRaises(ValueError,N['device534'],j,None,backend,2)
 def test_receipt_requires_requested_gpu(self):
  job=self.job();j={'read_json':lambda p,*a:json.loads(p.read_text())};p=job/'result.json';m={'sha':'a'*64}
  record={'result':{'choices':[{'message':{'content':'ok'},'finish_reason':'stop'}]},'backend':'vulkan-proof538','device':'vulkan1','model_sha':m['sha'],'gpu_kernel_proof':False,'gpu_graph_completion538':True};p.write_text(json.dumps(record))
  self.assertEqual(N['result534'](j,job,m,'vulkan-proof538',1)[0],'ok');self.assertRaises(ValueError,N['result534'],j,job,m,'vulkan-proof538',0)
if __name__=='__main__':unittest.main(verbosity=2)
