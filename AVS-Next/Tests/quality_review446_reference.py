"""Host-side independent pixel and sample-time checks; not GPU or SDK execution."""
from pathlib import Path
import random, unittest
R=Path(__file__).resolve().parents[1]
def times(lo,hi):return [lo,lo+(hi-lo-1)//2,hi-1]
def metrics(pixels):
    values=[(54*r+183*g+19*b)/256 for r,g,b,a in pixels]
    n=len(values)
    return round(100*sum(v<16 for v in values)/n,1),round(100*sum(v>239 for v in values)/n,1),round(sum(values)/n,1)
class Quality446(unittest.TestCase):
 def test_times(self):
    rng=random.Random(446)
    for _ in range(2000):
      a,b=rng.randrange(100000),rng.randrange(100000);ad,bd=rng.randrange(1,10000),rng.randrange(1,10000)
      t=sorted(set(times(a,a+ad)+times(b,b+bd)));self.assertLessEqual(len(t),6);self.assertTrue({a,a+ad-1,b,b+bd-1}<=set(t));self.assertTrue(all(a<=x<a+ad or b<=x<b+bd for x in t))
 def test_pixels(self):
    self.assertEqual(metrics([(0,0,0,255),(255,255,255,255),(128,128,128,255),(255,0,0,255)]),(25,25,109.2))
    self.assertEqual(metrics([(0,0,0,255)]*57600),(100,0,0))
    self.assertEqual(metrics([(255,255,255,255)]*57600),(0,100,255))
 def test_wiring(self):
    read=lambda p:(R/p).read_text(encoding='utf-8')
    rust=read('Core/avs_core/src/video_agent436.rs');self.assertIn('render_composite_plan(&stage.project,t)',rust);self.assertIn('render_composite_plan(&e.project,t)',rust);self.assertIn('review_render_plans_are_read_only',rust);self.assertIn('times.dedup()',rust)
    dart=read('Flutter/lib/quality_review446.dart');self.assertIn('await reviewGpuFrame446(spec)',dart);self.assertIn('layers.isEmpty',dart);self.assertIn('部分描画は評価しません',dart);self.assertIn('image.dispose()',dart);self.assertIn('withReviewGpu446',dart)
    ui=read('Flutter/lib/ai_docks.dart');self.assertIn('await reviewPlan446(plan)',ui);self.assertIn('identical(a.reviewedPlan446,plan)',ui);self.assertIn('reviewBeforeAuto446=false',ui)
    ai=read('Flutter/lib/ai_production.dart');self.assertIn('for(final f in frames)f.data',ai);self.assertIn('透明率は不明',ai)
if __name__=='__main__':unittest.main()
