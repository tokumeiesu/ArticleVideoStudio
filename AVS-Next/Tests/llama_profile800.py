from pathlib import Path
import json,re,runpy,tempfile,unittest
src=Path(__file__).resolve().parents[1]/'Flutter/assets/environment'
p=runpy.run_path(str(src/'llama_desktop538.py'))
class Receipts(unittest.TestCase):
 def test_verified_previous_workers_match_model_and_worker_receipt(self):
    choices=[v for v in p['verify'].__code__.co_consts if isinstance(v,str) and re.fullmatch('[0-9a-f]{64}',v)]
    self.assertGreaterEqual(len(choices),2)
    self.assertEqual(len(set(choices)),len(choices))
    for fingerprint in choices:
     with self.subTest(fingerprint=fingerprint), tempfile.TemporaryDirectory() as d:
      root=Path(d)
      identity=p['COMMIT']+'-538-cuda-'+fingerprint
      stage=root/'stage';stage.mkdir()
      exe=stage/'avs-llama-proof.exe';exe.write_bytes(b'test executable fixture')
      sha=p['M']['digest'](exe);p['M']['publish'](stage,root/identity,identity,exe)
      receipt=root/'proof538-cuda.json'
      row={'identity':identity,'model_sha':'a'*64,'executable_sha':sha}
      receipt.write_text(json.dumps(row))
      self.assertEqual(p['admission'](root,'win-x64','cuda','a'*64),root/identity/exe.name)
      with self.assertRaisesRegex(ValueError,'[Pp]rofile changed'):
       p['admission'](root,'win-x64','cuda','b'*64)
      for altered in (dict(row,identity=p['profile'](root,'win-x64','cuda')[1]),dict(row,executable_sha='f'*64)):
       receipt.write_text(json.dumps(altered))
       with self.assertRaisesRegex(ValueError,'[Pp]rofile changed'):
        p['admission'](root,'win-x64','cuda','a'*64)
if __name__=='__main__':unittest.main()
