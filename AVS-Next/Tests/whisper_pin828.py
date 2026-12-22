from pathlib import Path
import json,runpy,tempfile,unittest
P=Path(__file__).resolve().parents[1]
S=P/'Flutter/assets/environment'
PIN='2eeeba56e9edd762b4b38467bab96c2517163158'

class Parity(unittest.TestCase):
 def test_pins(self):
  runtime=runpy.run_path(str(S/'runtime_install.py'))
  gpu=runpy.run_path(str(S/'whisper_desktop531.py'))
  self.assertEqual(gpu['COMMIT'],runtime['WHISPER_COMMIT'])
  self.assertEqual(runtime['WHISPER_COMMIT'],PIN)
  for rel in ('Adapters/Android/whisper_build272.py','Adapters/iOS/whisper_build273.py'):
   self.assertIn("COMMIT='"+PIN+"'",(P/rel).read_text(encoding='utf8'))
  self.assertEqual((P/'Core/native_whisper/AvsWhisperJob272.cpp').read_bytes(),(S/'whisper/AvsWhisperJob272.cpp').read_bytes())
 def test_strict_cli_source_version(self):
  job=runpy.run_path(str(S/'whisper_job.py'))
  with tempfile.TemporaryDirectory() as tmp:
   root=Path(tmp); target=root/'v1.8.3';target.mkdir()
   (target/'source-commit.txt').write_text(PIN[:-1]+'1')
   with self.assertRaisesRegex(ValueError,'source identity'):job['runtime'](root,'linux-x64')
 def test_trailing_silence_not_extended(self):
  job=runpy.run_path(str(S/'whisper_job.py'))
  item={'offsets':{'from':1000,'to':3000},'text':'short'}
  result=job['parse_result'](json.dumps({'transcription':[item]}),16000*5)
  self.assertEqual(result['segments'],[{'start':1.0,'end':3.0,'text':'short'}])
 def test_previous_gpu_receipt_can_still_be_read(self):
  gpu=runpy.run_path(str(S/'whisper_desktop531.py'))
  V=gpu['verify'].__globals__['M']
  with tempfile.TemporaryDirectory() as tmp:
   root=Path(tmp); digest='3e1f7f947596e4995521a50e020fb32bc72291c8a7c92c6627415acbf953a397'
   identity=gpu['LEGACY_COMMIT']+'-531-cuda-'+digest
   source=root/'candidate';source.mkdir();worker=source/'avs-whisper-gpu.exe';worker.write_bytes(b'Test executable fixture')
   old=root/identity
   V['publish'](source,old,identity,worker)
   self.assertEqual(gpu['verify'](root,'win-x64','cuda'),old/worker.name)
if __name__=='__main__':unittest.main()
