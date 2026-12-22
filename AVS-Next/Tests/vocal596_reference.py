"""Real sealed bundle migration with substitute host; no real synthesis/build claim."""
import json, os, pathlib, runpy, sys, tempfile, unittest
from unittest.mock import patch
R=pathlib.Path(__file__).resolve().parents[1];D=R/'Flutter/assets/daw_runtime'
HOST='''import pathlib,sys,json
root=pathlib.Path(sys.argv[1]);singers=[{'id':p.name,'name':p.name} for p in (root/'Singers').iterdir()]
pathlib.Path(sys.argv[3]).write_text(json.dumps({'singers':singers,'phonemizers':['JapaneseCV']}))
'''
class Vocal596(unittest.TestCase):
 def setUp(self):
  if os.name=='nt':self.skipTest('POSIX fixture')
  self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=pathlib.Path(self.tmp.name)
  self.inst=runpy.run_path(str(D/'openutau_install.py'));self.m=self.inst['M'];self.worker=self.m['worker'];self.rid=self.m['rid']();self.commit=self.inst['COMMIT']
  base=self.root/'openutau';base_sha=self.bundle(base,False,False)
  (self.root/'receipt.json').write_text(json.dumps({'commit':self.commit,'rid':self.rid,'manifestSha256':base_sha}))
  temp=self.root/'old-bank';self.sha=self.bundle(temp,False,True);dest=self.root/'openutau-voices'/self.sha;dest.mkdir(parents=True);temp.rename(dest/'bundle');self.original=dest/'bundle'
  self.calls=0
 def bundle(self,path,batch,bank):
  (path/'host').mkdir(parents=True);(path/'voicebanks').mkdir();exe=path/'host/AvsOpenUtauHost';exe.write_text(f'#!{sys.executable}\n'+HOST);exe.chmod(0o755)
  if batch:(path/'host/avs-batch595.txt').write_text('batch fixture')
  if bank:(path/'voicebanks/fixture').mkdir();(path/'voicebanks/fixture/voice.wav').write_bytes(b'bank')
  return self.worker.seal(path)
 def build(self,dest,commit):
  self.calls+=1;candidate=dest/'candidate';sha=self.bundle(candidate,True,False);return {'candidate':str(candidate),'manifestSha256':sha,'rid':self.rid,'commit':commit}
 def upgrade(self):return self.inst['upgrade596'](self.root,self.rid,self.sha)
 def test_upgrade_preserves_old_model_and_reuses_candidate(self):
  before=self.worker.verify(self.original,self.sha)
  with patch.dict(self.m,{'build':self.build}):
   row=self.upgrade();self.assertEqual(row['source'],self.sha);self.assertNotEqual(row['sha'],self.sha);self.assertEqual(self.calls,1)
   self.assertEqual(self.upgrade(),row);self.assertEqual(self.calls,1)
   newer=self.worker.verify(pathlib.Path(row['path']),row['sha']);self.assertIn('host/avs-batch595.txt',newer['files']);self.assertEqual(newer['files']['voicebanks/fixture/voice.wav'],before['files']['voicebanks/fixture/voice.wav'])
   self.assertEqual(self.worker.verify(self.original,self.sha),before)
   # A different custom bank reuses the same new host.
   temp=self.root/'other-bank';self.bundle(temp,False,True);(temp/'voicebanks/fixture/voice.wav').write_bytes(b'other bank');(temp/'manifest.json').unlink();self.sha=self.worker.seal(temp);dest=self.root/'openutau-voices'/self.sha;dest.mkdir();temp.rename(dest/'bundle');self.assertEqual(self.upgrade()['source'],self.sha);self.assertEqual(self.calls,1)
 def test_failed_build_never_publishes(self):
  before=self.worker.verify(self.original,self.sha)
  def fail(*_):raise RuntimeError('fixture build failure')
  with patch.dict(self.m,{'build':fail}):
   with self.assertRaisesRegex(RuntimeError,'fixture build failure'):self.upgrade()
  self.assertFalse((self.root/'batch-host596/host').exists());self.assertFalse((self.root/'batch-host596'/('voice-'+self.sha)).exists());self.assertEqual(self.worker.verify(self.original,self.sha),before)
 def test_modified_original_and_derived_are_rejected(self):
  with patch.dict(self.m,{'build':self.build}):row=self.upgrade()
  bank=pathlib.Path(row['path'])/'voicebanks/fixture/voice.wav';bank.write_bytes(b'modified')
  with self.assertRaisesRegex(ValueError,'contents changed'):self.upgrade()
  self.worker.verify(self.original,self.sha)
  (self.original/'voicebanks/fixture/voice.wav').write_bytes(b'modified original')
  with self.assertRaisesRegex(ValueError,'contents changed'):self.upgrade()
 def test_already_batch_capable_skips_rebuild(self):
  temp=self.root/'new-bank';sha=self.bundle(temp,True,True);dest=self.root/'openutau-voices'/sha;dest.mkdir();temp.rename(dest/'bundle')
  with patch.dict(self.m,{'build':self.build}):row=self.inst['upgrade596'](self.root,self.rid,sha)
  self.assertEqual(row,{'path':str(dest/'bundle'),'sha':sha,'source':sha});self.assertEqual(self.calls,0);self.assertFalse((self.root/'batch-host596').exists())
 def test_priority_and_model_identity_wiring(self):
  s=(R/'Flutter/lib/daw_runtime.dart').read_text();q=(R/'Flutter/lib/vocal_queue586.dart').read_text();p=(R/'Flutter/lib/vocal_openutau587.dart').read_text();e=(R/'Flutter/lib/environment_openutau.dart').read_text()
  self.assertIn('upgradeOpenUtau596(python,b.sha',s);self.assertIn('preference:await _tetoPreference591(b.sha)',s);self.assertIn("identity='desktop:${runtime.sha}'",s);self.assertIn('priorityTick596:priorityTick596',s);self.assertIn('vocalDistance596(tick',q);self.assertIn('prioritizeVocalParts596(parts,priorityTick596)',p);self.assertIn('for(final part in parts){check();part.score.validate()',p);self.assertIn('高速ホスト更新未完了・従来ホストで続行',e)
if __name__=='__main__':unittest.main(verbosity=2)
