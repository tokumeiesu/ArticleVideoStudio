"""Host compiled GPU scheduler fixture + actual subprocess/receipt tests; no GPU hardware."""
import hashlib,json,os,pathlib,runpy,subprocess,tempfile,threading,time,unittest,wave
from environment530_whisper_gpu import ROOT,HEADER,FAKE
ASSETS=ROOT/'Flutter/assets/environment'; NATIVE=ASSETS/'whisper'
G=runpy.run_path(str(ASSETS/'whisper_desktop531.py')); W=runpy.run_path(str(ASSETS/'whisper_job.py'))
class Desktop(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.tmp=tempfile.TemporaryDirectory();cls.root=pathlib.Path(cls.tmp.name);cls.exe=cls.root/'avs-whisper-gpu'
  (cls.root/'whisper.h').write_text(HEADER)
  # Worker supplies the CPU-rejection stubs; fixture supplies GPU scheduler.
  fake=FAKE.split('extern "C" int avs_whisper_e10d_abi()',1)[0]
  (cls.root/'fixture.cpp').write_text('#include "whisper.h"\n#include <cstring>\n'+fake+'\n#include "AvsWhisperProof530.inc"\n')
  subprocess.run(['g++','-std=c++17','-pthread','-DAVS_WHISPER_GPU530="vulkan"','-I'+str(cls.root),'-I'+str(NATIVE),str(cls.root/'fixture.cpp'),*[str(NATIVE/n) for n in ('worker.cpp','AvsWhisperJob272.cpp','AvsWhisperGpu530.cpp')],'-o',str(cls.exe)],check=True)
 @classmethod
 def tearDownClass(cls):cls.tmp.cleanup()
 def setUp(self):
  self.tmpjob=tempfile.TemporaryDirectory(dir=self.root);self.addCleanup(self.tmpjob.cleanup);self.job=pathlib.Path(self.tmpjob.name);self.wav=self.job/'audio.wav';self.stop=threading.Event()
  with wave.open(str(self.wav),'wb') as w:w.setparams((1,2,16000,0,'NONE','not compressed'));w.writeframes(bytes(32000))
 def test_profiles(self):
  for rid,allowed in {'win-x64':{'cuda','vulkan'},'linux-x64':{'cuda','vulkan'},'linux-arm64':{'vulkan'},'osx-x64':{'metal'},'osx-arm64':{'metal'},'ios-arm64':set()}.items():
   for b in ('cpu','cuda','vulkan','metal'):
    self.assertEqual(G['allowed'](rid,b),b in allowed)
    if b not in allowed:self.assertRaises(ValueError,G['profile'],self.job,rid,b)
  self.assertNotEqual(G['profile'](self.job,'linux-x64','cuda')[0],G['profile'](self.job,'linux-x64','vulkan')[0])
 def test_source_mirrors(self):
  for n in ('AvsWhisperJob272.cpp','AvsWhisperGpu530.cpp','AvsWhisperProof530.inc'):
   self.assertEqual((NATIVE/n).read_bytes(),(ROOT/'Core/native_whisper'/n).read_bytes())
 def test_gpu_worker_success(self):
  self.assertIn('ABI 530',subprocess.check_output([str(self.exe),'--help'],text=True))
  self.assertEqual(G['infer'](self.exe,self.job/'日本語model',self.wav,self.job,self.stop)['segments'][0]['text'],'GPU fixture');self.assertFalse((self.job/'gpu-result.json').exists())
 def test_no_gpu_proof(self):
  for mode in ('wrong','cpuop','incomplete','fail','error'):
   with self.assertRaisesRegex(RuntimeError,'GPU proof failed'):G['infer'](self.exe,self.job/mode,self.wav,self.job,self.stop)
   self.assertFalse((self.job/'gpu-result.json').exists())
 def test_cancel_and_stale(self):
  self.stop.set();self.assertRaises(RuntimeError,G['infer'],self.exe,self.job/'model',self.wav,self.job,self.stop);self.stop.clear()
  p=self.job/'gpu-result.json';p.write_text('old');self.assertRaises(ValueError,G['infer'],self.exe,self.job/'model',self.wav,self.job,self.stop);self.assertEqual(p.read_text(),'old')
 def test_cancel_active_process(self):
  exe=self.job/'slow';exe.write_text('#!/usr/bin/env python3\nimport time,pathlib\nwhile not pathlib.Path("gpu-cancel").exists():time.sleep(.02)\n');exe.chmod(0o700)
  timer=threading.Timer(.2,self.stop.set);timer.start()
  try:self.assertRaisesRegex(RuntimeError,'cancelled',G['infer'],exe,self.job/'model',self.wav,self.job,self.stop)
  finally:timer.cancel();timer.join()
  self.assertTrue((self.job/'gpu-cancel').exists());self.assertFalse((self.job/'gpu-result.json').exists())
 def test_receipt_and_tampering(self):
  target,identity,name=G['profile'](self.job,'linux-x64','vulkan');stage=self.job/'stage';stage.mkdir();exe=stage/name;exe.write_bytes(self.exe.read_bytes());G['M']['publish'](stage,target,identity,exe)
  self.assertEqual(G['verify'](self.job,'linux-x64','vulkan'),target/name)
  (target/name).write_bytes(b'bad');self.assertRaises(ValueError,G['verify'],self.job,'linux-x64','vulkan')
 def test_user_model(self):
  f=self.job/'model.bin';f.write_bytes(b'fixture');name='local:'+json.dumps({'path':str(f),'size':7,'sha256':hashlib.sha256(b'fixture').hexdigest()})
  self.assertEqual(W['local_model'](name),f);self.assertIsNone(W['local_model']('tiny'));f.write_bytes(b'changed');self.assertRaises(ValueError,W['local_model'],name)
 def test_worker_dispatch_and_selection(self):
  s=(ASSETS/'whisper_job.py').read_text();d=(ROOT/'Flutter/lib/environment_whisper.dart').read_text()
  self.assertIn("if backend=='cpu':exe=runtime(root,rid)",s);self.assertIn("gpu['verify'](root,rid,backend)",s);self.assertIn("'backend':backend",d);self.assertIn("runner.check()",d)
if __name__=='__main__':unittest.main(verbosity=2)
