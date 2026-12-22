"""Execute real Python routing and owned HTTP child, with mocked Windows GPU discovery.
No CUDA/Vulkan hardware, actual llama.cpp executable, or model inference is tested.
"""
import json,os,pathlib,sys,unittest
from unittest.mock import patch
import vision457_loopback as fixture
from vision457_loopback import SERVER,J,L,png
ROOT=pathlib.Path(__file__).resolve().parents[1]

@unittest.skipIf(os.name=='nt','POSIX fixture')
class VisionGpu460(unittest.TestCase):
 def setUp(self):
  f=self.f=fixture.Test('test_success_actual_loopback');f.setUp();self.addCleanup(f.doCleanups);f.select()
  self.globals=J['run'].__globals__;self.assertIs(self.globals['L'],L)
  self.starts=f.root/'starts';self.calls=[]
  # Only OS detection, discovery and hardware memory measurements are substituted.
  # Keep the real runtime receipt verifier, model checks, HTTP and child shutdown.
  self.addCleanup(patch.stopall)
  patch.dict(self.globals,{'vision_windows460':lambda rid:rid=='win-x64','runtime':lambda root,rid:J['runtime'](root,'linux-x64')}).start()
  self.gpu=f.root/'gpu';self.gpu.mkdir();self.exe=self.gpu/'llama-server';self.pin=L['GPU_ASSETS']['cuda'][0][1]
  self.size=sum(v['size'] for v in f.pair.values())
 def prepare(self,backend,mode='vision457',**kwargs):
  f=self.f;device='CUDA0' if backend=='cuda' else 'Vulkan0' if backend=='vulkan' else 'none';self.mode=mode+'-'+backend
  script=SERVER.replace("arg('-ngl')=='0' and arg('--device')=='none'",f"arg('-ngl')=={('0' if backend=='cpu' else '99')!r} and arg('--device')=={device!r}")
  script=script.replace("assert pathlib.Path(arg('-m')).read_bytes().startswith",f"assert args.count('--device')==1\nwith open({str(self.starts)!r},'a') as f:f.write({backend!r}+'\\n')\nassert pathlib.Path(arg('-m')).read_bytes().startswith",1)
  self.exe.write_text('#!'+sys.executable+'\n'+script);self.exe.chmod(0o700)
  (self.gpu/'.avs-receipt.json').write_text(json.dumps({'archive_sha256':self.pin,'server':self.exe.name,'files':{self.exe.name:L['digest'](self.exe)}}))
  if backend=='cpu':
   f.exe.write_text('#!'+sys.executable+'\n'+script);f.exe.chmod(0o700);(f.runtime/'.avs-receipt.json').write_text(json.dumps({'archive_sha256':L['ASSETS'][f.rid][1],'server':f.exe.name,'files':{f.exe.name:L['digest'](f.exe)}}))
  def verified(root,b):
   self.calls.append(('verify',b));return L['verify'](self.gpu,self.pin,'llama-server')
  def select(root,size,context,*args):
   self.calls.append(('route',backend,size,context));self.assertEqual(size,self.size);return (verified(root,backend),backend,device,'fixture',12*1024**3)
  patch.dict(L,{'reserved_cuda':select,'choose_gpu':select,'gpu_verify':verified}).start()
  patch.dict(J['B'],{'advisory_need':lambda *args:None}).start()
  (f.job/'admission.json').write_text(json.dumps({'size':self.size,'route':self.mode,**kwargs}))
  if mode=='vision458':
   (f.job/'vision-batch458.json').write_text('[0,1,2,3]')
   for i in range(4):(f.job/f'vision-{i}.png').write_bytes(png(3,2))
 def run_job(self):
  f=self.f;J['run'](f.root,'win-x64',f.models,f.job,self.mode,f.stop)
 def result(self):return json.loads((self.f.job/'result.json').read_text())
 def test_cuda_single(self):
  self.prepare('cuda');self.run_job();self.assertEqual(self.result()['backend460'],'cuda');self.assertEqual(self.starts.read_text(),'cuda\n');self.assertEqual(self.calls[-1],('verify','cuda'))
 def test_vulkan_batch(self):
  self.prepare('vulkan','vision458');self.run_job();self.assertEqual(self.result()['backend460'],'vulkan');self.assertEqual(len(self.result()['frames']),4);self.assertEqual(self.starts.read_text(),'vulkan\n')
 def test_cpu_admitted(self):
  self.prepare('cpu');self.run_job();self.assertEqual(self.result()['backend460'],'cpu');self.assertEqual(self.calls,[]);self.assertEqual(self.starts.read_text(),'cpu\n')
 def test_wrong_admission_and_os(self):
  self.prepare('cuda',size=self.size-1);self.assertRaisesRegex(ValueError,'admission',self.run_job)
  (self.f.job/'admission.json').write_text(json.dumps({'size':self.size,'route':self.mode}));patch.dict(self.globals,{'vision_windows460':lambda _:False}).start();self.assertRaisesRegex(ValueError,'admission',self.run_job);self.assertFalse(self.starts.exists());self.assertEqual(self.calls,[])
 def test_vulkan_unavailable_no_cpu_retry(self):
  self.prepare('vulkan');patch.dict(L,{'choose_gpu':lambda *args:None}).start();self.assertRaisesRegex(ValueError,'no CPU retry',self.run_job);self.assertFalse(self.starts.exists());self.assertFalse((self.f.job/'result.json').exists())
 def test_wrong_device_no_launch(self):
  self.prepare('cuda');patch.dict(L,{'reserved_cuda':lambda *args:(self.exe,'cuda','Vulkan0','wrong',1)}).start();self.assertRaisesRegex(ValueError,'device mismatch',self.run_job);self.assertFalse(self.starts.exists())
 def test_gpu_failure_no_retry(self):
  self.f.select(b'X');self.size=sum(v['size'] for v in self.f.pair.values());self.prepare('cuda');self.assertRaisesRegex(ValueError,'Incomplete',self.run_job);self.assertEqual(self.starts.read_text(),'cuda\n');self.assertFalse((self.f.job/'result.json').exists())
 def test_wiring(self):
  s=(ROOT/'Flutter/lib/environment_llama_model.dart').read_text();self.assertEqual(s.count('final backend=await _runVision460(python,dir,'),2);self.assertEqual(s.count("result['backend460']!=backend"),2);self.assertIn('inferenceMemory.runWindowsLlama<String>(size',s);self.assertEqual(s.count("(pair['model']['size'] as int)+(pair['projector']['size'] as int)"),2)
if __name__=='__main__':unittest.main()
