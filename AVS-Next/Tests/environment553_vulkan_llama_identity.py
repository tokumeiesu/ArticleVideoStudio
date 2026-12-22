"""Actual LLM worker + mock pinned GGML/Vulkan APIs; no real GPU or model."""
import hashlib,json,os,pathlib,runpy,shutil,subprocess,tempfile,threading,unittest
from unittest.mock import patch
from environment538_desktop_llama_proof import HEADER
from environment548_vulkan_identity import VK
ROOT=pathlib.Path(__file__).resolve().parents[1];A=ROOT/'Flutter/assets/environment';L=runpy.run_path(str(A/'llama_desktop538.py'));M=L['M']
IDS=['0'*31+'1','0'*31+'2'];REQUEST={'messages':[{'role':'system','content':'system instruction'},{'role':'user','content':'hello'}],'max_tokens':32}
@unittest.skipIf(os.name=='nt','POSIX fixture compiler')
class VulkanWorker(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.addClassCleanup(cls.tmp.cleanup);cls.p=pathlib.Path(cls.tmp.name);cls.exe=cls.p/'avs-llama-proof'
  h=HEADER.replace('||strcmp(m[0].content,"system instruction")','').replace('vulkan{1,"Vulkan"};','vulkan{1,"VulkanA"},vulkan2{1,"VulkanB"};')
  h=h.replace('return 3;}','return 4;}',1).replace('return i==0?&cpu:i==1?&metal:&vulkan;', 'return i==0?&cpu:i==1?&metal:(i==2) != bool(std::getenv("AVS_TEST_REVERSE_GGML"))?&vulkan:&vulkan2;')
  h=h.replace('return gpu_mode==2?"wrong":d->name;','return gpu_mode==2?"wrong":(d==&vulkan||d==&vulkan2?"Vulkan":d->name);')
  h=h.replace('chosen=p.devices[0];','chosen=p.devices[0];if(auto expected=std::getenv("AVS_TEST_EXPECT_GPU")){if(strcmp(expected,chosen->name))return nullptr;}')
  h+='''\nstruct ggml_backend_dev_props{const char* device_id;};\ninline void ggml_backend_dev_get_props(Device* d,ggml_backend_dev_props* p){p->device_id=d==&vulkan?"0000:01:00.0":d==&vulkan2?(std::getenv("AVS_TEST_DUP_PCI")?"0000:01:00.0":"0000:02:00.0"):nullptr;}\n'''
  (cls.p/'llama.h').write_text(h);(cls.p/'ggml-backend.h').write_text('#include "llama.h"\n');(cls.p/'vulkan').mkdir()
  v=VK.replace('#include <cstring>','#include <cstring>\n#include <cstdlib>').replace('id->deviceUUID[15]=(uintptr_t)p;', 'static int calls=0;++calls;id->deviceUUID[15]=(uintptr_t)p;if(std::getenv("AVS_TEST_VK_CHANGE")&&calls>2)id->deviceUUID[14]=1;')
  (cls.p/'vulkan/vulkan.h').write_text(v)
  subprocess.run(['c++','-std=c++17','-pthread','-DAVS_LLAMA_GPU529="vulkan"','-DAVS_DESKTOP_DEVICE544=1','-DAVS_VULKAN_WORKER553=1','-I'+str(cls.p),str(A/'llama_proof/AvsAiE10.cpp'),str(A/'llama_proof/worker.cpp'),'-o',str(cls.exe)],check=True,timeout=45)
 def job(self):
  d=tempfile.TemporaryDirectory(dir=self.p);self.addCleanup(d.cleanup);return pathlib.Path(d.name)
 def infer(self,j,selector):return L['infer'](self.exe,j/'model',REQUEST,j,threading.Event(),vulkan_identity=selector)
 def test_select_and_restore_after_ordinal_change(self):
  with patch.dict(os.environ,{'AVS_TEST_EXPECT_GPU':'VulkanB'}):
   j=self.job();self.infer(j,'select:1');saved=(j/'vulkan-identity553.txt').read_text();self.assertEqual(saved,IDS[1])
   with patch.dict(os.environ,{'AVS_TEST_REVERSE_GGML':'1'}):
    j=self.job();self.infer(j,saved);self.assertFalse((j/'vulkan-identity553.txt').exists())
 def test_ambiguous_missing_or_remapped_rejected(self):
  for selector,extra in [('select:1',{'AVS_TEST_DUP_PCI':'1'}),('select:1',{'AVS_TEST_VK_CHANGE':'1'}),('0'*31+'3',{}),('select:2',{})]:
   with self.subTest(selector=selector,extra=extra),patch.dict(os.environ,extra),self.assertRaises(RuntimeError):
    j=self.job();self.infer(j,selector)
   self.assertFalse((j/'proof-text').exists());self.assertFalse((j/'vulkan-identity553.txt').exists())
 def test_selector_validation_and_environment(self):
  self.assertEqual(M['gpu_selection553']('vulkan','vulkan:select:1',setup=True),(-1,None,None,'select:1'))
  self.assertEqual(M['gpu_selection553']('vulkan','vulkan:'+IDS[1]),(-1,None,None,IDS[1]))
  for backend,s,setup in [('vulkan','vulkan:select:1',False),('vulkan','vulkan:select:64',True),('vulkan','vulkan:'+'0'*32,False),('metal','vulkan:'+IDS[1],False)]:
   with self.assertRaises(ValueError):M['gpu_selection553'](backend,s,setup=setup)
  with patch.dict(os.environ,{'AVS_GPU_ORDINAL544':'5','AVS_VULKAN_IDENTITY553':'bad','AVS_METAL_IDENTITY553':'bad'}):
   env=M['gpu_env553'](-1,vulkan=IDS[1]);self.assertNotIn('AVS_GPU_ORDINAL544',env);self.assertNotIn('AVS_METAL_IDENTITY553',env);self.assertEqual(env['AVS_VULKAN_IDENTITY553'],IDS[1]);self.assertNotIn('AVS_VULKAN_IDENTITY553',M['gpu_env553'](-1))
  with self.assertRaises(ValueError):runpy.run_path(str(A/'whisper_job.py'))['run'](self.p,'linux-x64',self.p,'base',self.job(),'setup',threading.Event(),'vulkan','vulkan:select:1')
 def test_job_setup_then_reuse(self):
  d=self.job();root=d/'linux-x64';root.mkdir();models=d/'models';models.mkdir();data=b'GGUF'+bytes(40);sha=hashlib.sha256(data).hexdigest();(models/(sha+'.gguf')).write_bytes(data);(root/'llm-model.json').write_text(json.dumps({'source':'local','file':'own.gguf','size':len(data),'sha':sha}))
  target,identity,exe=L['profile'](root,'linux-x64','vulkan');stage=d/'stage';stage.mkdir();shutil.copy2(self.exe,stage/exe);M['publish'](stage,target,identity,stage/exe)
  runner=runpy.run_path(str(A/'llama_job.py'));j=self.job()
  with patch.dict(os.environ,{'AVS_TEST_EXPECT_GPU':'VulkanB'}):
   runner['run'](root,'linux-x64',models,j,'accelerator-proof538-vulkan',threading.Event(),'vulkan:select:1');saved='vulkan:'+(j/'vulkan-identity553.txt').read_text();self.assertEqual(saved,'vulkan:'+IDS[1])
   j=self.job();(j/'request.json').write_text(json.dumps(REQUEST))
   with patch.dict(os.environ,{'AVS_TEST_REVERSE_GGML':'1'}):runner['run'](root,'linux-x64',models,j,'generate-proof547-vulkan',threading.Event(),saved)
   self.assertEqual(json.loads((j/'result.json').read_text())['choices'][0]['message']['content'],'あ')
   j=self.job();(j/'request.json').write_text(json.dumps(REQUEST))
   with patch.dict(os.environ,{'AVS_TEST_DUP_PCI':'1'}),self.assertRaises(RuntimeError):runner['run'](root,'linux-x64',models,j,'generate-proof547-vulkan',threading.Event(),saved)
   self.assertFalse((j/'result.json').exists())
if __name__=='__main__':unittest.main(verbosity=2)
