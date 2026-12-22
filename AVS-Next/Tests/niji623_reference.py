"""Independent numerical/source checks, not Flutter execution."""
import unittest, random, math, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def factor(lo,hi,default,t):
    d=lo+(hi-lo)*t-default
    span=default-lo if d<0 else hi-default
    return 0.0 if d==0 or span<=0 else max(-1,min(1,d/span))
def generate(xs,ys,existing,replace=False):
    return {(x,y):(fx,fy) for x,fx in enumerate(xs) for y,fy in enumerate(ys) if replace or (x,y) not in existing}
class Tests(unittest.TestCase):
    def test_asymmetric(self):
        self.assertEqual([factor(-2,6,2,t) for t in [0,.25,.5,.75,1]],[-1,-.5,0,.5,1])
        self.assertEqual([factor(0,1,0,t) for t in [0,.25,1]],[0,.25,1])
        self.assertEqual([factor(0,1,1,t) for t in [0,.25,1]],[-1,-.75,0])
    def test_random_axis(self):
        rng=random.Random(623)
        for _ in range(1000):
            lo=rng.uniform(-100,0);hi=rng.uniform(1,100);t=rng.uniform(.001,.999);default=lo+(hi-lo)*t
            vals=[factor(lo,hi,default,x/20) for x in range(21)]
            self.assertAlmostEqual(factor(lo,hi,default,t),0);self.assertAlmostEqual(vals[0],-1);self.assertAlmostEqual(vals[-1],1)
            self.assertEqual(vals,sorted(vals))
    def test_key_policy(self):
        existing={(0,0),(1,1)};xs=ys=[-1,0,1]
        out=generate(xs,ys,existing);self.assertEqual(len(out),7);self.assertFalse(existing&out.keys());self.assertEqual(len(generate(xs,ys,existing,True)),9)
    def test_source_wiring(self):
        s=(ROOT/'Flutter/lib/puppet_depth_batch623.dart').read_text();d=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()
        for v in ['PuppetDepthBake622.allowed','axis.initial','nx*ny>256','!replace&&previous','key.validateGrid','doc.editRoot','vertexOffsets','generated.isEmpty','PuppetDepthBake622.offsets']:
            self.assertIn(v,s)
        self.assertEqual(s.count('doc.editRoot('),1)
        for v in ['Depth → All Deform Keys','PuppetDepthBatch623.write','Preview key','written==0||error!=null','save(now,model,folder,result)']:
            self.assertIn(v,d)
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            upstream=z.read('nijigenerate-main/source/nijigenerate/commands/depth/bone.d').decode()
        self.assertIn('foreach (kp; keypoints)',upstream);self.assertIn('ngBuildDepthBoneGpuOffsetPacket',upstream)
if __name__=='__main__':unittest.main(verbosity=2)
