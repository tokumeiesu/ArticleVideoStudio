"""Independent interval/accumulation reference and source wiring checks.
Not a substitute for executing the Rust or Flutter SDK tests.
"""
from bisect import bisect_right
from pathlib import Path
import random, unittest
R=Path(__file__).resolve().parents[1]

def sample(pts,start,end):
    if start<0 or end<=start: raise ValueError('range')
    rows=[]
    for i in range(4):
        at=start+(end-start)*(2*i+1)//8
        j=max(0,bisect_right(pts,at)-1)
        if pts[j]<start and j+1<len(pts): j+=1
        if start<=pts[j]<end and (not rows or rows[-1]<pts[j]): rows.append(pts[j])
    return rows

class Test(unittest.TestCase):
    def test_intervals(self):
        rng=random.Random(462)
        for _ in range(2000):
            pts=[0]
            for _ in range(rng.randrange(1,100)): pts.append(pts[-1]+rng.randrange(1,100000))
            start=rng.randrange(pts[-1]+1); end=rng.randrange(start+1,pts[-1]+100001)
            rows=sample(pts,start,end)
            self.assertEqual(rows,sorted(set(rows)))
            self.assertLessEqual(len(rows),4)
            self.assertTrue(all(start<=t<end and t in pts for t in rows))
        self.assertEqual(sample([0,100,200,300],101,199),[])
        self.assertEqual(sample([0,100,200,300],100,101),[100])
    def test_wiring(self):
        files={p:(R/p).read_text() for p in ['Core/avs_core/src/video.rs','Core/avs_core/src/lib.rs','Flutter/lib/ai_production.dart','Flutter/lib/reference_media.dart','Flutter/lib/reference_dock.dart','Flutter/lib/main.dart']}
        for p,terms in {
          'Core/avs_core/src/video.rs':['start>=end||end>duration','time<start||time>=end','source.frame_count()'],
          'Core/avs_core/src/lib.rs':['VisionFrames462{path,start_us,end_us}','VisionSourceStamp462','rows.len()<=limit'],
          'Flutter/lib/ai_production.dart':["'op':'vision_frames462'",'mergeVision462','sourceStamp458:stamp'],
          'Flutter/lib/reference_media.dart':['byTime[t]','byTime.length>32','visionStamp462(stamp)','spreadVision462(sampled,4)'],
          'Flutter/lib/reference_dock.dart':['customRange462','append462','保存済みの全時点'],
          'Flutter/lib/main.dart':['await ClipStripCache.sourceStamp(proposal.path)','execute(proposal.command)'],
        }.items():
            for t in terms: self.assertIn(t,files[p])
if __name__=='__main__': unittest.main()
