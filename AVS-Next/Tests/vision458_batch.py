"""Real Python worker + owned local HTTP fixture. No actual AI model inference."""
import json, pathlib, unittest, os
import vision457_loopback as fixture
from vision457_loopback import SERVER, png, J, L

@unittest.skipIf(os.name=='nt','POSIX executable fixture')
class Batch(unittest.TestCase):
 def setUp(self):
  self.f=fixture.Test('test_success_actual_loopback');self.f.setUp();self.addCleanup(self.f.doCleanups)
  f=self.f
  # Write startup count and per-request identities; one server per batch.
  script=SERVER.replace("mode=pathlib.Path(arg('-m')).read_bytes()[9:10]", "mode=pathlib.Path(arg('-m')).read_bytes()[9:10]\ncount=pathlib.Path(arg('-m')).parent/'starts';count.write_text(count.read_text()+'1' if count.exists() else '1')\nseen=[]")
  script=script.replace("else:\n   assert self.path=='/v1/chat/completions';self.send({'choices':[{'finish_reason':'length' if mode==b'X' else 'stop','message':{'content':'赤色の画像です。'}}]})", "else:\n   assert self.path=='/v1/chat/completions';seen.append(img);self.send({'choices':[{'finish_reason':'length' if mode==b'X' and len(seen)==2 else 'stop','message':{'content':'フレーム'+str(len(seen))}}]})")
  assert 'seen.append(img)' in script
  f.exe.write_text('#!'+__import__('sys').executable+'\n'+script,encoding='utf8');f.exe.chmod(0o700)
  (f.runtime/'.avs-receipt.json').write_text(json.dumps({'archive_sha256':L['ASSETS'][f.rid][1],'server':'llama-server','files':{'llama-server':L['digest'](f.exe)}}))
 def prepare(self,mode=b'O',times=(0,123456,900000,4000000)):
  f=self.f;f.select(mode);(f.job/'vision-batch458.json').write_text(json.dumps(times));
  for i in range(len(times)):(f.job/f'vision-{i}.png').write_bytes(png(3,2))
 def run_batch(self):
  f=self.f;J['run'](f.root,f.rid,f.models,f.job,'vision458',f.stop)
 def test_four_frames_one_process(self):
  self.prepare();self.run_batch();f=self.f;r=json.loads((f.job/'result.json').read_text());self.assertTrue(r['vision_verified458']);self.assertEqual(r['frames'],[{'time_us':t,'text':'フレーム'+str(i+1)} for i,t in enumerate((0,123456,900000,4000000))]);self.assertEqual((f.models/'starts').read_text(),'1');self.assertEqual(r['model_sha'],f.pair['model']['sha']);self.assertEqual(r['projector_sha'],f.pair['projector']['sha'])
 def test_no_partial_output(self):
  self.prepare(b'X');self.assertRaisesRegex(ValueError,'Incomplete',self.run_batch);self.assertFalse((self.f.job/'result.json').exists());self.assertEqual((self.f.models/'starts').read_text(),'1')
 def test_invalid_samples_before_launch(self):
  for t in [(),(1,1),(3,2),(-1,),tuple(range(5)),(True,)]:
   with self.subTest(t=t):self.prepare(times=t);self.assertRaisesRegex(ValueError,'sample times',self.run_batch)
  self.assertFalse((self.f.models/'starts').exists())
 def test_cancel_and_bad_png(self):
  self.prepare();self.f.stop.set();self.assertRaisesRegex(RuntimeError,'cancelled',self.run_batch);self.f.stop.clear();(self.f.job/'vision-2.png').write_bytes(png(769,1));self.assertRaisesRegex(ValueError,'dimensions',self.run_batch);self.assertFalse((self.f.models/'starts').exists())
 def test_wiring(self):
  root=pathlib.Path(__file__).resolve().parents[1];lib=root/'Flutter/lib';core=(root/'Core/avs_core/src/lib.rs').read_text();video=(root/'Core/avs_core/src/video.rs').read_text();ai=(lib/'ai_production.dart').read_text();ctx=(lib/'reference_media.dart').read_text();main=(lib/'main.dart').read_text()
  for v in ['VisionFrames458{path}','SetVideoVision458{id,path','m.insert("VisionFrames458"']:self.assertIn(v,core)
  for v in ['source.frame_index([requested,1_000_000])','source.pts_us.as_ref()','source.verify_original()?','ImageRgb8(small)']:self.assertIn(v,video)
  for v in ["'op':'vision_frames458'",'worker.visionBatch458','visionRows458','sourceStamp458:stamp']:self.assertIn(v,ai)
  self.assertIn("'visual_samples':spreadVision462(sampled,4)",ctx);self.assertIn('await ClipStripCache.sourceStamp(proposal.path)',main)
if __name__=='__main__':unittest.main()
