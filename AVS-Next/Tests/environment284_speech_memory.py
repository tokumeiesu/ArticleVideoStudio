"""Test actual desktop speech admission paths; fixtures, not official inference."""
import pathlib, runpy, tempfile, unittest, json, hashlib
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];ENV=ROOT/'Flutter/assets/environment';DAW=ROOT/'Flutter/assets/daw_runtime'
B=runpy.run_path(str(ENV/'inference_budget.py'));M=B['MIB'];G=B['GIB']
class SpeechMemory(unittest.TestCase):
 def test_model_inventory_and_cache_link_dedup(self):
  with tempfile.TemporaryDirectory() as tmp:
   p=pathlib.Path(tmp);(p/'model.AIVMX').write_bytes(b'x'*16);(p/'encoder.onnx').write_bytes(b'1'*8);(p/'irrelevant.zip').write_bytes(b'0'*50)
   (p/'link.onnx').symlink_to(p/'encoder.onnx');self.assertEqual(B['speech_payload_bytes']((p,)),24)
   self.assertEqual(B['speech_payload_bytes']((p,),minimum=512*M),512*M)
 def test_external_model_link_rejected(self):
  with tempfile.TemporaryDirectory() as tmp:
   p=pathlib.Path(tmp);root=p/'root';root.mkdir();(p/'outside.onnx').write_bytes(b'x');(root/'model.onnx').symlink_to(p/'outside.onnx')
   with self.assertRaisesRegex(ValueError,'Unsafe speech model path'):B['speech_payload_bytes']((root,))
 def test_bad_model_size_and_missing_voicevox(self):
  with tempfile.TemporaryDirectory() as tmp:
   p=pathlib.Path(tmp);(p/'model.onnx').touch()
   with self.assertRaisesRegex(ValueError,'size limit'):B['speech_payload_bytes']((p,))
   with self.assertRaisesRegex(ValueError,'Missing verified'):B['guard_voicevox'](p)
 def test_actual_voice_worker_attempts_at_low_ram_before_loading(self):
  v=runpy.run_path(str(ENV/'voice_run.py'));g=v['run'].__globals__;bg=B['guard_voicevox'].__globals__
  with tempfile.TemporaryDirectory() as tmp:
   p=pathlib.Path(tmp);(p/'voicevox').mkdir();(p/'voicevox/0.vvm').write_bytes(b'fixture');job=p/'job';job.mkdir();manifest=p/'manifest.json';manifest.write_text('{}');(job/'request.json').write_text(json.dumps({'lines':[{'styleId':2}]}))
   pack={'entries':lambda root,target:[(p/'voicevox/0.vvm','a'*64,[],{2},'fixture')]}
   with patch.dict(g,{'installed':lambda root:(p,manifest)}),patch.dict(bg,{'available_memory':lambda:512*M}),patch.object(runpy,'run_path',side_effect=[pack,B,{'run':lambda *args,**kwargs:(_ for _ in ()).throw(RuntimeError('runtime reached'))}]):
    with self.assertRaisesRegex(RuntimeError,'runtime reached'):v['run'](p,job,'synthesize')
   self.assertTrue((job/'home').exists())
 def test_actual_voice_install_probe_attempts_at_low_ram_before_subprocess(self):
  v=runpy.run_path(str(ENV/'runtime_install.py'));bg=B['guard_voicevox'].__globals__
  with tempfile.TemporaryDirectory() as tmp:
   p=pathlib.Path(tmp);(p/'voicevox').mkdir();(p/'voicevox/0.vvm').write_bytes(b'fixture');(p/'voicevox/manifest.json').write_text('{}')
   with patch.dict(bg,{'available_memory':lambda:512*M}),patch.object(runpy,'run_path',return_value=B),patch('subprocess.run',side_effect=RuntimeError('runtime reached')):
    with self.assertRaisesRegex(RuntimeError,'runtime reached'):v['smoke_voice'](p,p/'worker.py')
 def test_actual_aivis_session_attempts_at_low_ram_before_engine(self):
  a=runpy.run_path(str(ENV/'aivis_install.py'));bg=B['guard_aivis'].__globals__
  with tempfile.TemporaryDirectory() as tmp:
   p=pathlib.Path(tmp);exe=p/'run';exe.write_bytes(b'fixture');home=p/'data'
   with patch.dict(bg,{'available_memory':lambda:2*G}),patch.object(runpy,'run_path',return_value=B),patch('subprocess.Popen',side_effect=RuntimeError('runtime reached')):
    with self.assertRaisesRegex(RuntimeError,'runtime reached'):
     with a['managed_session'](exe,home):self.fail('engine must not start')
   self.assertTrue(home.exists())
 def test_actual_teto_guard_attempts_at_low_ram_before_child(self):
  # Load from the actual staged directory layout used by the app.
  import shutil
  with tempfile.TemporaryDirectory() as tmp:
   p=pathlib.Path(tmp);scripts=p/'scripts';scripts.mkdir();(scripts/'environment').mkdir();(scripts/'MidiR129a').mkdir()
   for f in ('llama_install.py','runtime_install.py','voice_run.py','aivis_install.py','inference_budget.py'):shutil.copy2(ENV/f,scripts/'environment'/f)
   shutil.copy2(DAW/'teto_probe.py',scripts/'teto_probe.py');shutil.copy2(DAW/'MidiR129a/openutau.py',scripts/'MidiR129a/openutau.py')
   for f in ('MidiR129a/expression.py','MidiR128/worker.py','MidiR121/worker.py'):
    dst=scripts/f;dst.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(DAW/f,dst)
   t=runpy.run_path(str(scripts/'teto_probe.py'));tg=t['run'].__globals__;bg=B['guard_teto'].__globals__
   (p/'voicevox').mkdir();(p/'voicevox/0.vvm').write_bytes(b'fixture');bundle=p/'bundle';bundle.mkdir();job=p/'job';job.mkdir()
   with patch.dict(tg,{'verified':lambda *args:(p,p/'manifest',bundle,'a'*64)}),patch.dict(bg,{'available_memory':lambda:512*M}),patch.object(runpy,'run_path',return_value=B),patch('subprocess.Popen',side_effect=RuntimeError('runtime reached')):
    with self.assertRaisesRegex(RuntimeError,'runtime reached'):t['run'](p,p,'linux-x64',job)
   self.assertTrue((job/'input.json').exists())
 def test_openutau_exact_legacy_formula_and_manifest_identity(self):
  raw=b'{"schema":1,"engine":"OpenUtau 0.1.565","files":{"host/a":{"bytes":10},"voicebanks/b":{"bytes":100}}}'
  sha=hashlib.sha256(raw).hexdigest();self.assertEqual(B['openutau_estimate'](raw,sha,True),3072*M+200);self.assertEqual(B['openutau_estimate'](raw,sha,False),1024*M+200)
  with self.assertRaises(ValueError):B['openutau_estimate'](raw,'0'*64,True)
  bad=b'{"schema":1,"engine":"OpenUtau 0.1.565","files":{"voicebanks/a":{"bytes":10},"voicebanks/A":{"bytes":10}}}'
  with self.assertRaises(ValueError):B['openutau_estimate'](bad,hashlib.sha256(bad).hexdigest(),True)
 def test_openutau_real_entry_attempts_at_low_ram_before_worker_load(self):
  wrapper=runpy.run_path(str(DAW/'openutau_admission.py'));bg=B['guard_openutau'].__globals__
  with tempfile.TemporaryDirectory() as tmp:
   p=pathlib.Path(tmp);raw=json.dumps({'schema':1,'engine':'OpenUtau 0.1.565','files':{'voicebanks/a':{'bytes':100}}}).encode();(p/'manifest.json').write_bytes(raw)
   with patch.dict(bg,{'available_memory':lambda:2*G}),patch.object(runpy,'run_path',side_effect=[B,{'run':lambda *args:(_ for _ in ()).throw(RuntimeError('runtime reached'))}]) as load:
    with self.assertRaisesRegex(RuntimeError,'runtime reached'):wrapper['execute'](p,hashlib.sha256(raw).hexdigest(),'openutau-render',p/'input',p/'out',p/'extra')
    self.assertEqual(load.call_count,2)
   self.assertFalse((p/'out').exists())
 def test_openutau_entry_forwards_only_after_guard(self):
  wrapper=runpy.run_path(str(DAW/'openutau_admission.py'));p=pathlib.Path('/fixture');args=(p,'a'*64,'openutau-list',p/'input',p/'out',None);seen=[]
  def check(*args):seen.append(('guard',args))
  def run(*args):seen.append(('worker',args));return {'fixture':True}
  with patch.object(runpy,'run_path',side_effect=[{'guard_openutau':check},{'run':run}]):self.assertEqual(wrapper['execute'](*args),{'fixture':True})
  self.assertEqual(seen,[('guard',(p,'a'*64,False)),('worker',args)])
 def test_shared_admission_and_provider_switch_sources(self):
  lib=ROOT/'Flutter/lib'
  for name in ('environment_voice_execution','environment_speech','environment_aivis_execution','environment_aivis','environment_teto_execution','environment_teto_speech'):
   text=(lib/(name+'.dart')).read_text();self.assertIn('inferenceMemory.',text)
  a=(lib/'environment_aivis_execution.dart').read_text();self.assertIn('_memory?.release()',a);self.assertIn('inferenceMemory.claimExclusive',a)
  p=(lib/'speech_production.dart').read_text();self.assertIn('await _aivis.close();check();_aivis=InstalledAivis()',p);self.assertIn('await _switchSpeechProvider(voice.provider)',p);self.assertIn('await _switchSpeechProvider(provider)',p)
  d=(lib/'daw_runtime.dart').read_text();self.assertIn('runOpenUtauAdmission(bundle.path,bundle.sha,render:false',d);self.assertIn('runOpenUtauAdmission(bundle.path,bundle.sha,render:true',d);self.assertIn('openutau_admission.py',d)
  t=(lib/'environment_teto_speech.dart').read_text();self.assertIn('setCancellation(tetoSpeechEnvironment,',t);self.assertIn('finally{memory.release();}',t)
if __name__=='__main__':unittest.main(verbosity=2)
