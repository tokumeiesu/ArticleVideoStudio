"""Executable tests of the actual desktop worker memory checks (not Dart runtime)."""
import ctypes, pathlib, runpy, tempfile, threading, unittest
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/environment'
B=runpy.run_path(str(ASSETS/'inference_budget.py'));G=B['GIB'];M=B['MIB']
class Memory(unittest.TestCase):
 def test_linux_available_not_total_and_cgroup_cap(self):
  raw='MemTotal: 16000000 kB\nMemAvailable: 8000000 kB\n'
  self.assertEqual(B['linux_available'](raw),8192000000)
  self.assertEqual(B['linux_available'](raw,str(4*G),str(G)),3*G)
  self.assertEqual(B['linux_available'](raw,str(G),str(2*G)),0)
  self.assertEqual(B['linux_available'](raw,'max','0'),8192000000)
  with self.assertRaises(RuntimeError):B['linux_available']('MemTotal: 1000 kB')
 def test_mac_vm_stat(self):
  self.assertEqual(B['mac_available']('page size of 16384 bytes\nPages free: 10.\nPages inactive: 20.\n'),491520)
  with self.assertRaises(RuntimeError):B['mac_available']('page size of 16384 bytes\nPages free: 10.')
 def test_windows_layout_and_failure(self):
  self.assertEqual(ctypes.sizeof(B['MemoryStatus']),64)
  def query(p):
   m=ctypes.cast(p,ctypes.POINTER(B['MemoryStatus'])).contents;self.assertEqual(m.length,64);m.total=16*G;m.available=7*G;return 1
  self.assertEqual(B['windows_available'](query),7*G)
  with self.assertRaises(RuntimeError):B['windows_available'](lambda _:0)
 def test_legacy_peak_and_safety(self):
  self.assertEqual(B['peak']('llm',G),3*G);self.assertEqual(B['peak']('image',G),5*G);self.assertEqual(B['peak']('speech',G),4*G)
  for work in ('llm','image','speech','whisper','bert'):
   with self.assertRaises(ValueError):B['peak'](work,0)
   B['guard'](work,G,16*G)
   with self.assertRaises(RuntimeError):B['guard'](work,G,B['peak'](work,G)+256*M)
  with self.assertRaises(RuntimeError):B['guard']('llm',G,-1)
 def test_actual_host_sample(self):
  amount=B['available_memory']();self.assertIsInstance(amount,int);self.assertGreaterEqual(amount,0)
 def test_llm_attempts_runtime_at_low_ram(self):
  j=runpy.run_path(str(ASSETS/'llama_job.py'));g=j['generate'].__globals__
  with tempfile.TemporaryDirectory() as t:
   model=pathlib.Path(t)/'test.gguf';model.write_bytes(b'GGUF')
   body={'messages':[{'role':'system','content':'test'},{'role':'user','content':'test'}],'max_tokens':32}
   with patch.dict(g['B'],{'available_memory':lambda:512*M}),patch.dict(g,{'session':lambda *args: (_ for _ in ()).throw(RuntimeError('runtime reached'))}):
    with self.assertRaisesRegex(RuntimeError,'runtime reached'):j['generate'](None,model,body,threading.Event())
 def test_diffusion_attempts_runtime_at_low_ram(self):
  d=runpy.run_path(str(ASSETS/'diffusion_job.py'));g=d['generate'].__globals__
  with tempfile.TemporaryDirectory() as t:
   model=pathlib.Path(t)/'test';model.write_bytes(b'fixture');req=dict(prompt='test',negative='',width=256,height=256,steps=1,seed=1)
   with patch.dict(g['B'],{'available_memory':lambda:2*G}),patch.dict(g,{'load':lambda *args:(_ for _ in ()).throw(RuntimeError('runtime reached'))}):
    with self.assertRaisesRegex(RuntimeError,'runtime reached'):d['generate'](None,model,req,pathlib.Path(t)/'out.png',threading.Event())
 def test_shared_source_wiring(self):
  lib=ROOT/'Flutter/lib'
  for name,work in [('bundled_llama','llm'),('bundled_whisper','whisper'),('bundled_voice','speech'),('bundled_aivis_frontend','bert'),('environment_llama_model','llm'),('environment_whisper','whisper'),('environment_diffusion','image')]:
   s=(lib/(name+'.dart')).read_text()
   if work=='bert':
    self.assertIn("inferenceMemory.run(MemoryNeed('BERT特徴量バッチ',inferencePeak(InferenceWork.bert",s);self.assertIn('+32*memoryMiB',s)
   else:self.assertIn('inferenceMemory.runModel(InferenceWork.'+work,s)
  for os in ('Windows','Linux','macOS','Android','iOS'):
   self.assertIn('environmentHostAvailableBytes()', (ROOT/'Adapters'/os/'native_library.dart').read_text())
  s=(lib/'inference_memory.dart').read_text();self.assertIn('finally{lease.release();}',s);self.assertIn('owner?._releaseExclusive();',s);self.assertIn('void _releaseExclusive(){if(_exclusiveSetup!=null){_exclusiveSetup=null;notifyListeners();}}',s)
  for file in ('environment_llama_model.dart','environment_diffusion.dart'):
   self.assertIn("'inference_budget.py'",(lib/file).read_text())
  self.assertIn('assets/environment/inference_budget.py',(ROOT/'Flutter/pubspec.yaml').read_text())
  self.assertIn('AI推論メモリ予約（推定）',(lib/'environment_setup.dart').read_text())
  self.assertIn('runner.cancel',(lib/'environment_whisper.dart').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
