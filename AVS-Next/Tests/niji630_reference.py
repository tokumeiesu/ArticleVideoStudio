"""Independent endpoint interpolation and transaction reference; source wiring, not Dart execution."""
import copy, random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def factor(lo,hi,initial,t):
    d=lo+(hi-lo)*t-initial
    return max(-1,min(1,d/(initial-lo if d<0 else hi-initial))) if d else 0

def pose(x,y,slots):
    a,b=slots.get(0 if x<0 else 1,{}),slots.get(2 if y<0 else 3,{})
    return {i:tuple(abs(x)*p+abs(y)*q for p,q in zip(a.get(i,[0]*6),b.get(i,[0]*6))) for i in a.keys()|b.keys()}

def bake(previous, xs,ys,slots,replace=False):
    out=copy.deepcopy(previous);n=0
    for ix,x in enumerate(xs):
        for iy,y in enumerate(ys):
            if replace or (ix,iy) not in out:
                out[ix,iy]=pose(x,y,slots);n+=1
    return out,n
class Tests(unittest.TestCase):
    def test_asymmetric_axes(self):
        rng=random.Random(630)
        for _ in range(1000):
            lo=rng.uniform(-10,0);hi=rng.uniform(1,10);default=rng.uniform(lo,hi)
            self.assertAlmostEqual(factor(lo,hi,default,0),-1)
            self.assertAlmostEqual(factor(lo,hi,default,1),1)
            self.assertAlmostEqual(factor(lo,hi,default,(default-lo)/(hi-lo)),0,places=10)
            self.assertAlmostEqual(factor(lo,hi,default,(default-lo)/(hi-lo)/2),-.5)
    def test_endpoint_independence(self):
        slots={0:{1:(-2,0,0,0,0,0)},1:{1:(4,0,0,0,0,0)},3:{1:(0,8,0,0,0,0),2:(0,0,0,12,0,0)}}
        self.assertEqual(pose(-.5,.25,slots),{1:(-1,2,0,0,0,0),2:(0,0,0,3,0,0)})
        self.assertEqual(pose(1,0,slots)[1],slots[1][1]);self.assertEqual(pose(0,-1,slots)[1],(0,)*6)
    def test_preserve_and_replace(self):
        rng=random.Random(630)
        for _ in range(500):
            previous={(x,y):'old' for x in range(5) for y in range(5) if rng.random()<.5};original=copy.deepcopy(previous)
            out,n=bake(previous,[-1,-.5,0,.5,1],[-1,-.5,0,.5,1],{1:{1:(1,)*6}})
            self.assertEqual(n,25-len(previous));self.assertEqual(previous,original)
            self.assertTrue(all(out[k]==v for k,v in previous.items()))
            self.assertEqual(bake(out,[-1,-.5,0,.5,1],[-1,-.5,0,.5,1],{},True)[1],25)
    def test_wiring(self):
        code=(ROOT/'Flutter/lib/puppet_skin_batch630.dart').read_text();ui=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()
        for token in ['PuppetSkin628.offsets','PuppetDepthBatch623.factor','if(!replace){kept++;continue;}','if(generated.isEmpty)return (doc,0,kept)','vertexOffsets','nx*ny>256']:
            self.assertIn(token,code)
        self.assertEqual(code.count('doc.editRoot('),1)
        for token in ['PuppetSkinBatch630.write','endpoints630','Map<int,SkinPose628>.of(poses)','全キーを生成・確認','全キーに適用','now.snapshot[\'revision\']!=revision','candidate==null||ik&&ikError!=null']:
            self.assertIn(token,ui)
if __name__=='__main__':unittest.main(verbosity=2)
