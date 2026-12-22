"""Actual worker/receipt/probe/HTTP tests; fixture emulates MTL0, no Apple GPU."""
import json,os,pathlib,sys,unittest
from unittest.mock import patch
import vision457_loopback as fixture
from vision457_loopback import SERVER,J,L,png
ROOT=pathlib.Path(__file__).resolve().parents[1]

@unittest.skipIf(os.name=='nt','POSIX executable fixture')
class VisionMetal461(unittest.TestCase):
 def setUp(self):
  f=self.f=fixture.Test('test_success_actual_loopback');f.setUp();self.addCleanup(f.doCleanups);f.select()
  self.globals=J['run'].__globals__;self.calls=f.root/'calls';self.rid='osx-arm64'
  self.sha=L['ASSETS'][self.rid][1];self.runtime=f.root/self.sha;self.runtime.mkdir();self.exe=self.runtime/'llama-server'
  self.addCleanup(patch.stopall);patch.dict(self.globals,{'vision_metal461':lambda rid:rid=='osx-arm64'}).start()
  self.budgets=[];patch.dict(J['B'],{'advisory_need':lambda *args:self.budgets.append(args)}).start()
 def prepare(self,mode='vision457',inventory='  MTL0: Apple M3 (8192 MiB, 7000 MiB free)',admission=True,backend='metal'):
  f=self.f;self.mode=mode+('-metal' if backend=='metal' else '');size=sum(v['size'] for v in f.pair.values())
  script=SERVER
  if backend=='metal':
   script=script.replace("arg('-ngl')=='0' and arg('--device')=='none' and '--no-mmproj-offload' in args","arg('-ngl')=='99' and arg('--device')=='MTL0' and '--mmproj-offload' in args and arg('--mmproj-device')=='MTL0' and '--no-mmproj-offload' not in args")
  script=script.replace("assert pathlib.Path(arg('-m')).read_bytes().startswith",f"assert not any(k.startswith(('MTMD_','LLAMA_ARG_','GGML_')) for k in os.environ)\nwith open({str(self.calls)!r},'a') as f:f.write({backend!r}+'\\n')\nassert pathlib.Path(arg('-m')).read_bytes().startswith",1)
  self.exe.write_text('#!'+sys.executable+'\nimport sys\nif sys.argv[1:]==["--list-devices"]:\n print('+repr(inventory)+');sys.exit(0)\n'+script);self.exe.chmod(0o700)
  (self.runtime/'.avs-receipt.json').write_text(json.dumps({'archive_sha256':self.sha,'server':self.exe.name,'files':{self.exe.name:L['digest'](self.exe)}}))
  if admission:(f.job/'admission.json').write_text(json.dumps({'size':size,'route':self.mode}))
  if mode=='vision458':
   (f.job/'vision-batch458.json').write_text('[0,1,2,3]')
   for i in range(4):(f.job/f'vision-{i}.png').write_bytes(png(3,2))
 def run_job(self):
  f=self.f;J['run'](f.root,self.rid,f.models,f.job,self.mode,f.stop)
 def result(self):return json.loads((self.f.job/'result.json').read_text())
 def test_metal_single(self):
  self.prepare()
  with patch.dict(os.environ,{'MTMD_BACKEND_DEVICE':'none','LLAMA_ARG_DEVICE':'none','GGML_METAL_DISABLE':'1'}):self.run_job()
  self.assertEqual(self.result()['backend460'],'metal');self.assertEqual(self.calls.read_text(),'metal\n');self.assertEqual(self.result()['projector_sha'],self.f.pair['projector']['sha']);self.assertEqual(self.budgets[0][1],L['gpu_need'](sum(v['size'] for v in self.f.pair.values()),J['CONTEXT'])+512*L['MIB'])
 def test_metal_batch(self):
  self.prepare('vision458');self.run_job();self.assertEqual(self.result()['backend460'],'metal');self.assertEqual(len(self.result()['frames']),4);self.assertEqual(self.calls.read_text(),'metal\n')
 def test_cpu_default_unchanged(self):
  self.prepare(backend='cpu');self.run_job();self.assertEqual(self.result()['backend460'],'cpu');self.assertEqual(self.calls.read_text(),'cpu\n')
 def test_admission_os_and_size(self):
  self.prepare();p=self.f.job/'admission.json';p.write_text('{"size":1,"route":"vision457-metal"}');self.assertRaisesRegex(ValueError,'admission',self.run_job)
  self.prepare();patch.dict(self.globals,{'vision_metal461':lambda rid:False}).start();self.assertRaisesRegex(ValueError,'admission',self.run_job);self.assertFalse(self.calls.exists())
 def test_invalid_device_inventory(self):
  for inv in ('CPU only','MTL1: Apple (8000 MiB, 7000 MiB free)','MTL0: Apple (8000 MiB, 7000 MiB free)\nMTL1: Apple (8000 MiB, 7000 MiB free)','MTL0: Apple (8000 MiB, 9000 MiB free)'):
   with self.subTest(inventory=inv):self.prepare(inventory=inv);self.assertRaises(ValueError,self.run_job);self.assertFalse(self.calls.exists())
 def test_no_retry_after_failure(self):
  self.f.select(b'X');self.prepare();self.assertRaisesRegex(ValueError,'Incomplete',self.run_job);self.assertEqual(self.calls.read_text(),'metal\n');self.assertFalse((self.f.job/'result.json').exists())
 def test_cancel_before_probe(self):
  self.prepare();self.f.stop.set();self.assertRaisesRegex(RuntimeError,'cancelled',self.run_job);self.assertFalse(self.calls.exists())
 def test_wiring(self):
  s=(ROOT/'Flutter/lib/environment_llama_model.dart').read_text();d=(ROOT/'Flutter/lib/reference_dock.dart').read_text();a=(ROOT/'Flutter/lib/ai_docks.dart').read_text()
  self.assertIn('visionMetal461=ValueNotifier<bool>(false)',s);self.assertIn("platform.environmentLlamaRid=='osx-arm64'",s);self.assertIn("inferenceMemory.runExclusiveSetup<String>('視覚LLM Metal",s);self.assertIn("return 'metal'",s);self.assertIn('valueListenable:visionMetal461',d);self.assertIn('backend460"]=="metal"?"Metal":"CPU"',a)
if __name__=='__main__':unittest.main()
