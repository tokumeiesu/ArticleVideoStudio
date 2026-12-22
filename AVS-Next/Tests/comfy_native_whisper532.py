"""Real CPU audio conversion + compiled fake-GPU subprocess; no actual GPU."""
import importlib.util,json,os,pathlib,runpy,sys,tempfile,time,types,unittest,wave,hashlib
from unittest.mock import patch
import environment531_desktop_whisper as fixture
ASSETS,G=fixture.ASSETS,fixture.G
ROOT=ASSETS.parents[2]
N=runpy.run_path(str(ASSETS.parent/'embedded_python/comfy_whisper532.py'))
class Native(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  fixture.Desktop.setUpClass();cls.addClassCleanup(fixture.Desktop.tearDownClass)
  import torch
  cls.torch=torch
 def setUp(self):
  tmp=tempfile.TemporaryDirectory();self.addCleanup(tmp.cleanup);self.root=pathlib.Path(tmp.name);self.beat=self.root/'heartbeat';self.beat.touch();self.ai=self.root/'ai-runtime';self.rid='linux-x64';self.runtime=self.ai/'whisper'/self.rid;self.runtime.mkdir(parents=True)
  model=self.root/'model.bin';model.write_bytes(b'fixture');self.name='local:'+json.dumps(dict(path=str(model),size=7,sha256=hashlib.sha256(b'fixture').hexdigest()));self.model=model
  self.record=self.runtime/'model-selection.json';self.record.write_text(json.dumps(dict(name=self.name,backend='vulkan')))
  target,identity,name=G['profile'](self.runtime,self.rid,'vulkan');stage=self.root/'stage';stage.mkdir();exe=stage/name;exe.write_bytes(fixture.Desktop.exe.read_bytes());exe.chmod(0o700);G['M']['publish'](stage,target,identity,exe)
 def test_selection(self):
  self.assertEqual(N['selection532'](self.ai,self.rid,G),(self.runtime,'vulkan',self.name));self.record.write_text(json.dumps(dict(name=self.name,backend='cpu')))
  with self.assertRaises(ValueError):N['selection532'](self.ai,self.rid,G)
 def test_pcm(self):
  t=self.torch;out=self.root/'out.wav';N['pcm532'](dict(sample_rate=16000,waveform=t.zeros(1,2,16000)),out,t,None)
  with wave.open(str(out),'rb') as f:self.assertEqual((f.getnchannels(),f.getnframes(),f.getframerate()),(1,16000,16000))
  for x in (t.zeros(2,1,16000),t.full((1,1,16000),float('nan')),t.zeros(1,3,16000)):
   with self.assertRaises(ValueError):N['pcm532'](dict(sample_rate=16000,waveform=x),out,t,None)
 def test_resample(self):
  t=self.torch;out=self.root/'out.wav';N['pcm532'](dict(sample_rate=8000,waveform=t.zeros(1,1,8000)),out,t,lambda x,a,b:x.repeat_interleave(2));
  with wave.open(str(out),'rb') as f:self.assertEqual(f.getnframes(),16000)
 def test_node(self):
  calls=[];mm=types.SimpleNamespace(throw_exception_if_processing_interrupted=lambda:None,unload_all_models=lambda:calls.append('unload'),soft_empty_cache=lambda:calls.append('empty'));comfy=types.ModuleType('comfy');comfy.model_management=mm
  with patch.dict(sys.modules,{'comfy':comfy}):
   node=N['build_node532'](self.ai,self.rid,ASSETS,self.beat)();text,segments=node.transcribe(dict(sample_rate=16000,waveform=self.torch.zeros(1,1,16000)))
   self.assertEqual(text,'GPU fixture');self.assertEqual(json.loads(segments)['segments'][0]['text'],text);self.assertEqual(calls,['unload','empty']);self.assertFalse((self.root/'avs-native-active532').exists());self.assertEqual(list(self.root.glob('avs-comfy-whisper-*')),[])
   self.model.write_bytes(b'changed')
   with self.assertRaises(ValueError):node.transcribe(dict(sample_rate=16000,waveform=self.torch.zeros(1,1,16000)))
 def test_cancel(self):
  stop=N['Stop532'](self.beat,lambda:None);self.assertFalse(stop.is_set());(self.root/'avs-native-stop532').touch();self.assertTrue(stop.is_set());(self.root/'avs-native-stop532').unlink();self.beat.unlink();self.assertTrue(stop.is_set())
 def test_install(self):
  runtime=self.root/'runtime';name=N['install532'](runtime,self.ai,self.rid,ASSETS,self.beat);p=runtime/'custom_nodes'/name/'__init__.py';spec=importlib.util.spec_from_file_location('test_native532',p,submodule_search_locations=[str(p.parent)]);mod=importlib.util.module_from_spec(spec)
  with patch.dict(sys.modules,{'test_native532':mod}):spec.loader.exec_module(mod);self.assertEqual(mod.NODE_CLASS_MAPPINGS['AVSNativeWhisper532'].RETURN_TYPES,('STRING','STRING'))
  with self.assertRaises(FileExistsError):N['install532'](runtime,self.ai,self.rid,ASSETS,self.beat)
 def test_transcript_validation(self):
  for seg in (dict(start=0,end=2,text='bad'),dict(start=float('nan'),end=1,text='bad'),dict(start=1,end=.5,text='bad')):
   with self.assertRaises(ValueError):N['transcript532']({'segments':[seg]},1)
 def test_heartbeat_worker(self):
  # A missing heartbeat is rejected before or during the fixture worker.
  # Real kill under long GPU kernels still requires an actual GPU test.
  self.beat.unlink();import subprocess
  env=dict(os.environ,AVS_WHISPER_OWNER_HEARTBEAT=str(self.beat));out=subprocess.run([str(fixture.Desktop.exe),'model','audio.wav'],cwd=self.root,env=env,capture_output=True,timeout=5);self.assertEqual(out.returncode,74)
 def test_integration_sources(self):
  backend=(ASSETS.parent/'embedded_python/comfy_backend483.py').read_text();dart=(ROOT/'Flutter/lib/environment_embedded_python.dart').read_text();self.assertIn('registry=(runtime,[*names,name])',backend);self.assertIn('if rid is not None and not manager:',backend);self.assertIn("'avs_native_rid532':rid",dart)
if __name__=='__main__':unittest.main(verbosity=2)
