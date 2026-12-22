"""Actual owned Python vision batch fixture plus Dart integration checks (not Dart execution)."""
import unittest, pathlib, json
import vision458_batch as v
R=pathlib.Path(__file__).resolve().parents[1]
class Review459(unittest.TestCase):
 def test_ordinal_batch(self):
  f=v.Batch('test_four_frames_one_process');f.setUp();self.addCleanup(f.doCleanups)
  f.prepare(times=(0,1,2,3));f.run_batch();result=json.loads((f.f.job/'result.json').read_text());self.assertEqual([x['time_us'] for x in result['frames']],[0,1,2,3]);self.assertEqual((f.f.models/'starts').read_text(),'1')
 def test_incomplete_batch(self):
  f=v.Batch('test_no_partial_output');f.setUp();self.addCleanup(f.doCleanups);f.prepare(b'X',times=(0,1,2,3));self.assertRaisesRegex(ValueError,'Incomplete',f.run_batch);self.assertFalse((f.f.job/'result.json').exists())
 def test_wiring(self):
  lib=R/'Flutter/lib';a=(lib/'ai_production.dart').read_text();q=(lib/'quality_review446.dart').read_text();ui=(lib/'ai_docks.dart').read_text()
  self.assertIn('visible.first,if(visible.length>1)visible.last',q);self.assertIn("p.seconds,'before'",q);self.assertIn("p.seconds,'after'",q);self.assertIn('inputs.map((v)=>v.id)',a);self.assertIn('visionRows458(raw[\'frames\'],ids)',a)
  self.assertEqual(a.count('visual459?await _describeReview459(frames,epoch,r,check)'),2);self.assertIn('視覚評価モデルが変更されました',a);self.assertIn('reviewVision459=revisedObservations',a);self.assertIn('if(v)reviewBeforeAuto446=true',ui);self.assertIn('automatic&&(!visualFirst||reviewFirst)',ui);self.assertIn('reviewUsedVision459==visual',ui)
if __name__=='__main__':unittest.main()
