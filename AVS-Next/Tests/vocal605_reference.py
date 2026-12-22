"""Parallel host protocol and GPU receipt tests; no real model or GPU claim."""
import contextlib,json,os,pathlib,runpy,threading,unittest
from unittest.mock import patch
from vocal595_reference import Vocal595 as Fixture
R=pathlib.Path(__file__).resolve().parents[1]
class Vocal605(Fixture):
 def test_two_hosts_and_cached_replay(self):
  rows=json.loads(self.request.read_text());extra=json.loads(json.dumps(rows[-1]));extra['score']['notes'][0]['pitch']=64;rows.append(extra);self.request.write_text(json.dumps(rows))
  with patch.dict(self.entry.__globals__,{'parallel_candidate605':lambda *a:True}):
   self.assertEqual(self.render('parallel'),{'count':4})
  self.assertEqual(self.calls(),['--batch595']);self.assertEqual((self.cache/self.sha/'parallel605'/self.sha/'data/Cache/calls595').read_text().splitlines(),['--batch595'])
  for i in range(4):self.assertTrue((self.root/f'parallel/phrase-{i}/receipt.json').is_file())
  self.render('replay');self.assertEqual(self.calls(),['--batch595'])
 def test_two_hosts_really_overlap(self):
  barrier=threading.Barrier(2,timeout=5);calls=[]
  @contextlib.contextmanager
  def session(*args):yield ('m','other'),None
  def render(root,sha,jobs,s,work,cancel_file=None):
   calls.append((s,tuple(jobs)));barrier.wait()
  self.entry.__globals__['parallel_batch605']({'song_session373':session,'render_batch595':render},self.bundle,self.sha,list(range(4)),('m','first'),self.root,self.cache,None)
  self.assertCountEqual(calls,[(('m','first'),(0,2)),(('m','other'),(1,3))])
 def test_parallel_partial_failure(self):
  rows=json.loads(self.request.read_text());extra=json.loads(json.dumps(rows[-1]));extra['score']['notes'][0]['pitch']=64;rows.append(extra);self.request.write_text(json.dumps(rows))
  with patch.dict(self.entry.__globals__,{'parallel_candidate605':lambda *a:True}),patch.dict(os.environ,{'AVS_TEST_BATCH595':'fail'}):self.render('fail605')
  self.assertEqual(self.calls(),['--batch595','single','single']);self.assertTrue((self.root/'fail605/batch595.failure.txt').is_file())
  self.render('cached605');self.assertEqual(len(self.calls()),3)
 def test_low_count_uses_single_host(self):self.assertFalse(self.entry.__globals__['parallel_candidate605'](self.bundle,self.sha,3))
class Gpu605(unittest.TestCase):
 def test_pins_and_receipt_integrity(self):
  import tempfile
  m=runpy.run_path(str(R/'Flutter/assets/environment/runtime_install.py'))
  for rid,rows in m['VOICE_GPU605'].items():
   self.assertEqual(len(rows),2)
   for row in rows:self.assertRegex(row[3],r'^[0-9a-f]{64}$')
   with tempfile.TemporaryDirectory() as tmp:
    root=pathlib.Path(tmp);stage=root/'stage';stage.mkdir();lib=stage/m['gpu_lib_name605'](rid);lib.write_bytes(b'fixture');m['publish'](stage,root/'gpu605',m['gpu_identity605'](rid),lib)
    self.assertEqual(m['verified_voice_gpu605'](root,rid).read_bytes(),b'fixture')
    (root/'gpu605'/lib.name).write_bytes(b'corrupt');self.assertRaises(ValueError,m['verified_voice_gpu605'],root,rid)
if __name__=='__main__':unittest.main(verbosity=2)
