"""Host policy and local model worker tests. Runtime inference is substituted only at the loader boundary."""
import pathlib,runpy,tempfile,json,hashlib,threading,struct,unittest
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];E=ROOT/'Flutter/assets/environment';G=1024**3
L=runpy.run_path(str(E/'llama_job.py'));D=runpy.run_path(str(E/'diffusion_job.py'));B=runpy.run_path(str(E/'inference_budget.py'))
class Policy(unittest.TestCase):
 def test_large_descriptors(self):
  for api,ext in ((L,'gguf'),(D,'safetensors')):
   m={'source':'local','file':'my.'+ext,'sha':'a'*64,'size':150*G};self.assertEqual(api['validate'](m),m)
   with self.assertRaises(ValueError):api['validate'](dict(m,sha='bad'))
  self.assertGreater(B['peak']('llm',150*G),150*G)
 def test_unavailable_ram_not_rejection(self):
  for free in (0,1,512*1024**2):
   with patch.dict(B['advisory_need'].__globals__,{'available_memory':lambda:free}):B['advisory']('llm',150*G)
  def missing():raise OSError('probe unavailable')
  with patch.dict(B['advisory_need'].__globals__,{'available_memory':missing}):B['advisory']('image',150*G)
 def test_local_llm_selection_only_after_probe(self):
  with tempfile.TemporaryDirectory() as t:
   root=pathlib.Path(t);models=root/'models';models.mkdir();job=root/'job';job.mkdir();raw=b'GGUF'+bytes(64);m=dict(source='local',file='personal.gguf',size=len(raw),sha=hashlib.sha256(raw).hexdigest());L['path_for'](models,m).write_bytes(raw);(job/'local-model.json').write_text(json.dumps(m));sel=root/'llm-model.json';sel.write_text('{}');g=L['run'].__globals__
   with patch.dict(g,{'runtime':lambda *a:'exe','generate':lambda *a,**k:(_ for _ in ()).throw(RuntimeError('fixture load failure'))}):
    with self.assertRaisesRegex(RuntimeError,'fixture load failure'):L['run'](root,'win-x64',models,job,'import-local',threading.Event())
   self.assertEqual(sel.read_text(),'{}')
   calls=[]
   with patch.dict(g,{'runtime':lambda *a:'exe','generate':lambda *a,**k:calls.append((a,k))}):L['run'](root,'win-x64',models,job,'import-local',threading.Event())
   self.assertEqual(json.loads(sel.read_text()),m);self.assertTrue(calls[0][1]['probe']);L['path_for'](models,m).write_bytes(raw+b'x')
   with self.assertRaises(ValueError):L['verify_model'](models,m)
 def test_local_checkpoint_integrity(self):
  with tempfile.TemporaryDirectory() as t:
   root=pathlib.Path(t);raw=struct.pack('<Q',8)+b'{      }'+bytes(32);m=dict(source='local',file='personal.safetensors',size=len(raw),sha=hashlib.sha256(raw).hexdigest());p=D['model_path'](root,m);p.write_bytes(raw);self.assertEqual(D['verify_model'](root,m),p);p.write_bytes(raw[:-1]+b'x')
   with self.assertRaises(ValueError):D['verify_model'](root,m)
 def test_single_batch_button_and_manual_models(self):
  lib=ROOT/'Flutter/lib';s=(lib/'environment_setup.dart').read_text();self.assertEqual(s.count("label:const Text('環境を一括導入・検証')"),1);self.assertIn('!_manual.contains(e.key)&&!_optional.contains(e.key)',s);self.assertIn('await e.value.action!()',s);self.assertIn('automatic:_batch',s);self.assertIn("'llama.local','diffusion.local'",s);self.assertIn('if(!mounted||_stop)break',s);self.assertIn('manual&&entry.action!=null',s);self.assertIn("'whisper.local':item(",s);self.assertIn("'whisper.mobile.accelerator','whisper.local'",s)
  local=(lib/'local_gguf322.dart').read_text();self.assertIn('source.openRead()',local);self.assertNotIn('source.readAsBytes()',local);self.assertIn('sha256.bind(part.openRead()',local)
if __name__=='__main__':unittest.main(verbosity=2)
