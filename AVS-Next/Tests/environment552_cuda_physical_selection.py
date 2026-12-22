"""Mock physical CUDA driver + real owned subprocesses. No physical GPU claim."""
import ctypes as C, hashlib,json,os,pathlib,runpy,shutil,subprocess,tempfile,threading,unittest,uuid,wave
from types import SimpleNamespace
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]; A=ROOT/'Flutter/assets/environment'
M=runpy.run_path(str(A/'runtime_install.py'));G=M['cuda_ids552'].__globals__
L=runpy.run_path(str(A/'llama_desktop538.py'));W=runpy.run_path(str(A/'whisper_desktop531.py'))
IDS=['GPU-'+str(uuid.UUID(int=n)) for n in (1,2)]
REQUEST={'messages':[{'role':'system','content':'system instruction'},{'role':'user','content':'hello'}],'max_tokens':32}

def libraries(ids,*,bad=False):
 def count(out):out._obj.value=len(ids);return 0
 def get(out,i):out._obj.value=i;return 0
 def uid(out,i):out._obj.bytes[:]=uuid.UUID(ids[i.value][4:]).bytes;return 0
 def handle(key,out):out._obj.value=ids.index(key.decode())+1;return 0
 def getid(h,out,n):out.value=(('MIG-'+ids[h.value-1][4:]) if bad else ids[h.value-1]).encode();return 0
 d=SimpleNamespace(cuInit=lambda *_:0,cuDeviceGetCount=count,cuDeviceGet=get,cuDeviceGetUuid_v2=uid)
 n=SimpleNamespace(nvmlInit_v2=lambda:0,nvmlDeviceGetHandleByUUID=handle,nvmlDeviceGetUUID=getid,nvmlShutdown=lambda:0)
 return lambda name,*a,**k:d if 'cuda' in str(name) else n

@unittest.skipIf(os.name=='nt','POSIX native fixture')
class PhysicalCuda(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.addClassCleanup(cls.tmp.cleanup);cls.p=pathlib.Path(cls.tmp.name)
  src=cls.p/'fixture.cpp';cls.exe=cls.p/'fixture'
  src.write_text(r'''#include <cstdlib>
#include <cstring>
#include <fstream>
int main(int argc,char** argv){
 if(argc!=3)return 2;
 auto mask=std::getenv("CUDA_VISIBLE_DEVICES"),wanted=std::getenv("AVS_TEST_UUID552"),ordinal=std::getenv("AVS_GPU_ORDINAL544");
 if(!mask||!wanted||strcmp(mask,wanted)||!ordinal||strcmp(ordinal,"0"))return 3;
 if(strstr(argv[2],".wav")){std::ofstream f("gpu-result.json");f<<"{\"segments\":[{\"text\":\"physical fixture\"}]}";}
 else{std::ofstream f("proof-text");f<<"physical fixture";}
 return 0;
}''')
  subprocess.run(['c++','-std=c++17',str(src),'-o',str(cls.exe)],check=True,timeout=30)
 def job(self):
  d=tempfile.TemporaryDirectory(dir=self.p);self.addCleanup(d.cleanup);return pathlib.Path(d.name)
 def test_driver_matches_physical_identity(self):
  with patch.object(C,'CDLL',side_effect=libraries(IDS)):
   self.assertEqual(M['cuda_ids552'](),IDS)
   self.assertEqual(M['gpu_selection552']('cuda','physical:1',setup=True),(-1,IDS[1]))
  with patch.object(C,'CDLL',side_effect=libraries(IDS[::-1])):
   self.assertEqual(M['gpu_selection552']('cuda',IDS[1]),(-1,IDS[1]))
   env=M['gpu_env552'](-1,IDS[1]);self.assertEqual(env['CUDA_VISIBLE_DEVICES'],IDS[1]);self.assertEqual(env['AVS_GPU_ORDINAL544'],'0')
  with patch.object(C,'CDLL',side_effect=libraries(IDS,bad=True)):
   with self.assertRaises(ValueError):M['cuda_ids552']()
  with patch.object(C,'CDLL',side_effect=libraries([IDS[0],IDS[0]])):
   with self.assertRaises(ValueError):M['cuda_ids552']()
 def test_refuses_missing_malformed_conflicting_and_external_masks(self):
  with patch.object(C,'CDLL',side_effect=libraries([IDS[0]])):
   for backend,value,setup in [('cuda',IDS[1],False),('vulkan',IDS[0],False),('cuda','physical:0',False),('cuda','physical:1',True),('cuda','GPU-00000000-0000-0000-0000-000000000000',False),('cuda','1',False)]:
    with self.subTest(value=value),self.assertRaises(ValueError):M['gpu_selection552'](backend,value,setup=setup)
   with self.assertRaises(ValueError):M['gpu_env552'](1,IDS[0])
   for key in ('CUDA_VISIBLE_DEVICES','GGML_CUDA_VISIBLE_DEVICES','CUDA_DEVICE_ORDER'):
    with patch.dict(os.environ,{key:'0'}),self.assertRaises(ValueError):M['gpu_env552'](-1,IDS[0])
 def test_llm_and_whisper_owned_processes_mask_uuid(self):
  with patch.object(C,'CDLL',side_effect=libraries(IDS[::-1])),patch.dict(os.environ,{'AVS_TEST_UUID552':IDS[1]}):
   job=self.job();result=L['infer'](self.exe,job/'model',REQUEST,job,threading.Event(),cuda_uuid=IDS[1]);self.assertEqual(result['choices'][0]['message']['content'],'physical fixture');self.assertFalse((job/'proof-text').exists())
   job=self.job();result=W['infer'](self.exe,job/'model',job/'audio.wav',job,threading.Event(),cuda_uuid=IDS[1]);self.assertEqual(result['segments'][0]['text'],'physical fixture');self.assertFalse((job/'gpu-result.json').exists())
 def test_disappearance_after_worker_discards_output(self):
  for module,call,file in [(L,lambda j:L['infer'](self.exe,j/'model',REQUEST,j,threading.Event(),cuda_uuid=IDS[1]),'proof-text'),(W,lambda j:W['infer'](self.exe,j/'model',j/'audio.wav',j,threading.Event(),cuda_uuid=IDS[1]),'gpu-result.json')]:
   j=self.job();g=module['M']['cuda_ids552'].__globals__
   with patch.dict(g,{'cuda_ids552':unittest.mock.Mock(side_effect=[IDS,[IDS[0]]])}),patch.dict(os.environ,{'AVS_TEST_UUID552':IDS[1]}),self.assertRaises(ValueError):call(j)
   self.assertFalse((j/file).exists())
 def test_llm_setup_receipt_and_restart(self):
  j=self.job();root=j/'linux-x64';root.mkdir();models=j/'models';models.mkdir();data=b'GGUF'+bytes(40);sha=hashlib.sha256(data).hexdigest();(models/(sha+'.gguf')).write_bytes(data);(root/'llm-model.json').write_text(json.dumps({'source':'local','file':'own.gguf','size':len(data),'sha':sha}))
  target,identity,exe=L['profile'](root,'linux-x64','cuda');stage=j/'stage';stage.mkdir();shutil.copy2(self.exe,stage/exe);L['M']['publish'](stage,target,identity,stage/exe)
  probe=self.job();worker=runpy.run_path(str(A/'llama_job.py'))
  with patch.object(C,'CDLL',side_effect=libraries(IDS)),patch.dict(os.environ,{'AVS_TEST_UUID552':IDS[1]}):worker['run'](root,'linux-x64',models,probe,'accelerator-proof538-cuda',threading.Event(),'physical:1')
  saved=(probe/'gpu-identity552.txt').read_text();self.assertEqual(saved,IDS[1]);job=self.job();(job/'request.json').write_text(json.dumps(REQUEST))
  with patch.object(C,'CDLL',side_effect=libraries(IDS[::-1])),patch.dict(os.environ,{'AVS_TEST_UUID552':saved}):
   runpy.run_path(str(A/'llama_job.py'))['run'](root,'linux-x64',models,job,'generate-proof547-cuda',threading.Event(),saved)
  self.assertEqual(json.loads((job/'result.json').read_text())['choices'][0]['message']['content'],'physical fixture')
  job=self.job();(job/'request.json').write_text(json.dumps(REQUEST))
  with patch.object(C,'CDLL',side_effect=libraries([IDS[0]])),self.assertRaises(ValueError):worker['run'](root,'linux-x64',models,job,'generate-proof547-cuda',threading.Event(),saved)
  self.assertFalse((job/'result.json').exists())
 def test_whisper_setup_receipt_and_restart(self):
  j=self.job();root=j/'runtime';root.mkdir();models=j/'models';models.mkdir();model=models/'own.bin';model.write_bytes(b'fixture');name='local:'+json.dumps({'path':str(model),'size':7,'sha256':hashlib.sha256(b'fixture').hexdigest()})
  target,identity,exe=W['profile'](root,'linux-x64','cuda');stage=j/'stage';stage.mkdir();shutil.copy2(self.exe,stage/exe);W['M']['publish'](stage,target,identity,stage/exe)
  probe=self.job();worker=runpy.run_path(str(A/'whisper_job.py'))
  with patch.object(C,'CDLL',side_effect=libraries(IDS)),patch.dict(os.environ,{'AVS_TEST_UUID552':IDS[1]}):worker['run'](root,'linux-x64',models,name,probe,'setup',threading.Event(),'cuda','physical:1')
  saved=(probe/'gpu-identity552.txt').read_text();self.assertEqual(saved,IDS[1]);job=self.job()
  with wave.open(str(job/'audio.wav'),'wb') as f:f.setparams((1,2,16000,0,'NONE','not compressed'));f.writeframes(bytes(32000))
  with patch.object(C,'CDLL',side_effect=libraries(IDS[::-1])),patch.dict(os.environ,{'AVS_TEST_UUID552':saved}):runpy.run_path(str(A/'whisper_job.py'))['run'](root,'linux-x64',models,name,job,'transcribe',threading.Event(),'cuda',saved)
  self.assertEqual(json.loads((job/'transcript.json').read_text())['segments'][0]['text'],'physical fixture')
  (job/'transcript.json').unlink()
  with patch.object(C,'CDLL',side_effect=libraries([IDS[0]])),self.assertRaises(ValueError):worker['run'](root,'linux-x64',models,name,job,'transcribe',threading.Event(),'cuda',saved)
  self.assertFalse((job/'transcript.json').exists())
if __name__=='__main__':unittest.main(verbosity=2)
