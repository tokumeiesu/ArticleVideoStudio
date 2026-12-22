"""Actual ctypes/subprocess and CPU tensor conversion; mock diffusion library, no GPU."""
import hashlib,json,os,pathlib,runpy,shutil,struct,subprocess,sys,tempfile,time,types,unittest,zlib
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/environment';BRIDGE=ASSETS.parent/'embedded_python'
N=runpy.run_path(str(BRIDGE/'comfy_diffusion533.py'));W=runpy.run_path(str(BRIDGE/'comfy_whisper532.py'));D=runpy.run_path(str(ASSETS/'diffusion_job.py'))

def png():
 def chunk(kind,data):return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data))
 return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',256,256,8,2,0,0,0))+chunk(b'IDAT',zlib.compress((b'\0'+b'\xff\0\0'*256)*256))+chunk(b'IEND',b'')

@unittest.skipUnless(sys.platform.startswith('linux') and shutil.which('cc'),'Linux native fixture required')
class Native(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  tmp=tempfile.TemporaryDirectory();cls.addClassCleanup(tmp.cleanup);p=pathlib.Path(tmp.name);src=p/'fixture.c';cls.lib=p/'libavs_diffusion.so';src.write_text('''#include <stdio.h>
#include <string.h>
#include <stdint.h>
#include <unistd.h>
#include <stdatomic.h>
static atomic_int cancelled;
int avs_diffusion_e11_abi(void){return 11003;}
int avs_diffusion_graph_abi(void){return 1;}
int avs_diffusion_e11_backend(const char *p,char*out,int n){if(strcmp(p,"vulkan")&&strcmp(p,"vulkan1"))return -1;snprintf(out,n,"%s",!strcmp(p,"vulkan1")?"vulkan1":"vulkan0");return 0;}
void avs_diffusion_e11_reset(void){atomic_store(&cancelled,0);}
void avs_diffusion_e11_cancel(void){atomic_store(&cancelled,1);}
int avs_diffusion_e11_run(const char*m,const char*d,const char*t,const char*v,const char*p,const char*n,int w,int h,int s,int64_t seed,int frames,int fps,int th,const char*b,const char*out,void(*cb)(int,int),char*err,int cap){
if(strcmp(b,"vulkan0")&&strcmp(b,"vulkan1"))return -1;
if(!strcmp(p,"wait")){for(int i=0;i<500&&!atomic_load(&cancelled);i++)usleep(20000);return -1;}
if(!strcmp(p,"fail"))return -1;
unsigned char data[]={'''+','.join(map(str,png()))+'''};FILE*f=fopen(out,"wb");if(!f)return -1;fwrite(data,1,sizeof(data),f);fclose(f);return 1;}
''');subprocess.run(['cc','-shared','-fPIC','-O2',str(src),'-o',str(cls.lib)],check=True)
 def setUp(self):
  tmp=tempfile.TemporaryDirectory();self.addCleanup(tmp.cleanup);self.home=pathlib.Path(tmp.name);self.beat=self.home/'heartbeat';self.beat.touch();self.ai=self.home/'ai';self.rid='linux-x64';self.base=self.ai/'diffusion'/self.rid;self.root=self.base/'vulkan';self.root.mkdir(parents=True);self.choice=self.base/'active-backend282.txt';self.choice.write_text('vulkan');rev=D['profile_revision'](self.rid,'vulkan');stage=self.home/'stage';stage.mkdir();lib=stage/self.lib.name;shutil.copy2(self.lib,lib);D['M']['publish'](stage,self.root/rev,rev,lib)
  self.assets=self.home/'assets';self.assets.mkdir();
  for name in ('diffusion_job.py','llama_install.py','runtime_install.py','aivis_install.py','whisper_job.py','inference_budget.py'):shutil.copy2(ASSETS/name,self.assets/name)
  for name in ('comfy_whisper532.py','comfy_diffusion533.py'):shutil.copy2(BRIDGE/name,self.assets/name)
  raw=struct.pack('<Q',2)+b'{}'+b'fake model';sha=hashlib.sha256(raw).hexdigest();self.record=dict(source='local',file='fixture.safetensors',size=len(raw),sha=sha);models=self.ai/'models/diffusion';models.mkdir(parents=True);self.model=models/(sha+'.safetensors');self.model.write_bytes(raw);(self.root/'model.json').write_text(json.dumps(self.record));(self.root/'python.json').write_text(json.dumps(dict(runtime=rev,python=sys.executable)))
  self.job=self.home/'job';self.job.mkdir();self.request=dict(prompt='test',negative='',width=256,height=256,steps=1,seed=42);self.write_request();self.stop=W['Stop532'](self.beat,lambda:None)
 def write_request(self): (self.job/'request.json').write_text(json.dumps(self.request))
 def execute(self):N['execute533'](pathlib.Path(sys.executable),self.ai,self.rid,self.assets,self.job,self.beat,'vulkan',self.stop)
 def test_worker_real_ctypes_and_receipt(self):
  self.execute();D['png_check'](self.job/'image.png',256,256);self.assertEqual(json.loads((self.job/'receipt.json').read_text()),dict(backend='vulkan',model_sha=self.record['sha'],gpu_kernel_proof=False))
 def test_node_image_output(self):
  import torch
  calls=[];comfy=types.ModuleType('comfy');comfy.model_management=types.SimpleNamespace(throw_exception_if_processing_interrupted=lambda:None,unload_all_models=lambda:calls.append('unload'),soft_empty_cache=lambda:calls.append('empty'))
  with patch.dict(sys.modules,{'comfy':comfy}):
   node=N['build_node533'](self.ai,self.rid,self.assets,self.beat,W['Stop532'])();image,=node.generate(**self.request)
   self.assertEqual(tuple(image.shape),(1,256,256,3));self.assertEqual(image.dtype,torch.float32);self.assertEqual(image[0,0,0].tolist(),[1.,0.,0.]);self.assertEqual(calls,['unload','empty']);self.assertFalse((self.home/'avs-native-active532').exists());self.assertEqual(list(self.home.glob('avs-comfy-diffusion-*')),[])
 def test_explicit_device_receipt(self):
  self.request['device']='vulkan1';self.write_request();self.execute();self.assertEqual(json.loads((self.job/'receipt.json').read_text())['device'],'vulkan1')
 def test_cpu_and_unsupported(self):
  for backend in ('cpu','metal','cuda','invalid'):
   self.choice.write_text(backend)
   with self.assertRaises(ValueError):N['profile533'](self.ai,self.rid,self.assets)
 def test_model_tamper(self):
  self.model.write_bytes(b'changed')
  with self.assertRaises(RuntimeError):self.execute()
  self.assertFalse((self.job/'receipt.json').exists())
 def test_runtime_tamper(self):
  lib=D['runtime'](self.root,self.rid,'vulkan');lib.write_bytes(b'changed')
  with self.assertRaises(RuntimeError):self.execute()
  self.assertFalse((self.job/'receipt.json').exists())
 def test_cancel(self):
  import threading
  self.request['prompt']='wait';self.write_request();timer=threading.Timer(.5,lambda:(self.home/'avs-native-stop532').touch());timer.start()
  try:
   with self.assertRaises(RuntimeError):self.execute()
  finally:timer.cancel();timer.join()
  self.assertFalse((self.job/'receipt.json').exists())
 def test_failed_generation(self):
  self.request['prompt']='fail';self.write_request()
  with self.assertRaises(RuntimeError):self.execute()
  self.assertFalse((self.job/'image.png').exists());self.assertFalse((self.job/'receipt.json').exists())
 def test_lock_contention(self):
  with N['setup_lock533'](self.base):
   with self.assertRaises(RuntimeError):self.execute()
  self.assertFalse((self.job/'receipt.json').exists())
 def test_no_overwrite(self):
  out=self.job/'image.png';out.write_bytes(b'original')
  with self.assertRaises(RuntimeError):self.execute()
  self.assertEqual(out.read_bytes(),b'original')
 def test_direct_output_guard(self):
  import threading
  out=self.job/'image.png';out.write_bytes(b'original')
  with self.assertRaisesRegex(ValueError,'output already exists'):D['generate'](None,self.model,self.request,out,threading.Event(),'vulkan')
  self.assertEqual(out.read_bytes(),b'original')
 def test_parent_pipe_closed(self):
  self.request['prompt']='wait';self.write_request()
  p=subprocess.Popen([sys.executable,'-I','-S','-B',str(self.assets/'comfy_diffusion533.py'),str(self.ai),self.rid,str(self.assets),str(self.job),str(self.beat),'vulkan'],stdin=subprocess.PIPE,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
  try:
   time.sleep(.4);p.stdin.close();self.assertNotEqual(p.wait(timeout=14),0);self.assertFalse((self.job/'receipt.json').exists())
  finally:
   if p.poll() is None:p.kill();p.wait()
 def test_invalid_request(self):
  self.request['width']=100;self.write_request()
  with self.assertRaises(RuntimeError):self.execute()
  self.assertFalse((self.job/'receipt.json').exists())
if __name__=='__main__':unittest.main(verbosity=2)
