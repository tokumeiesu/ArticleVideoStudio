"""Independent nested Dynamic Grid reference, upstream source and wiring checks."""
import math, random, unittest, io, zipfile, tarfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

def sample(v,x,y):
    u=max(0,min(1,x));w=max(0,min(1,y))
    return tuple(sum(q[k]*a for q,a in zip(v,((1-u)*(1-w),u*(1-w),(1-u)*w,u*w))) for k in range(2))
def add(a,b):return tuple(x+y for x,y in zip(a,b))
def propagate(parent,rest,own,dynamic):
    return [add(q,sample(parent,* (add(p,q) if dynamic else p))) for p,q in zip(rest,own)]
class Tests(unittest.TestCase):
    def test_dynamic_parent(self):
        rest=[(0,0),(1,0),(0,1),(1,1)];own=[(.2,0)]*4;outer=[(0,0),(1,0),(0,0),(1,0)]
        a=propagate(outer,rest,own,False);b=propagate(outer,rest,own,True)
        self.assertEqual(a,[(.2,0),(1.2,0),(.2,0),(1.2,0)])
        self.assertEqual(b,[(.4,0),(1.2,0),(.4,0),(1.2,0)])
    def test_random_affine_dynamic(self):
        rng=random.Random(632)
        for _ in range(1500):
            a,b,c,d,e,f=[rng.uniform(-20,20) for _ in range(6)]
            outer=[(a*x+b*y+c,d*x+e*y+f) for x,y in [(0,0),(1,0),(0,1),(1,1)]]
            p=(rng.random(),rng.random());q=(rng.uniform(-.4,.4),rng.uniform(-.4,.4))
            for dynamic in (False,True):
                x,y=add(p,q) if dynamic else p;x=max(0,min(1,x));y=max(0,min(1,y))
                expected=(q[0]+a*x+b*y+c,q[1]+d*x+e*y+f)
                actual=propagate(outer,[p],[q],dynamic)[0]
                for i in (0,1):self.assertAlmostEqual(actual[i],expected[i],places=10)
    def test_identity_and_three_levels(self):
        rest=[(0,0),(1,0),(0,1),(1,1)];own=[(.2,0)]*4;outer=[(0,0),(1,0),(0,0),(1,0)]
        for dynamic in (False,True):self.assertEqual(propagate([(0,0)]*4,rest,own,dynamic),own)
        inner=propagate(outer,rest,own,True)
        leaf=propagate(inner,[(.25,.5)],[(.1,0)],True)[0]
        self.assertAlmostEqual(leaf[0],.1+.4*(1-.35)+1.2*.35)
    def test_upstream_and_wiring(self):
        with zipfile.ZipFile('/mnt/data/nijiexpose-main.zip') as z:
            with tarfile.open(fileobj=io.BytesIO(z.read('nijiexpose-main/vendor/nicxlive.tar.gz')),mode='r:gz') as t:
                cpp=t.extractfile(next(n for n in t.getnames() if n.endswith('/core/nodes/grid_deformer.cpp'))).read().decode()
                for token in ['if (dynamic && !origDeformation.empty()', 'transformAdd(samplePoints, origDeformation', 'upsertDeformPostProcessFilter', 'if (!path->physicsEnabled()) return res;']:
                    self.assertIn(token,cpp)
        g=(ROOT/'Flutter/lib/puppet_grid_deformer612.dart').read_text();u=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()
        for token in ['cp[i]+delta[i]',"grid.raw['dynamic']==true?c.vertices:base.parts[c.index].vertices",'warp631(grid,c,sampleXY,cp,combined)','warped[i]-cp[i]','canDragNested632',"p.raw['dynamic'] is! bool"]:self.assertIn(token,g)
        for token in ['canDragNested632(doc,part.index)','Dynamic親Gridの子は数値で編集してください','directScope617(doc,part.index)||PuppetGridDeformer612.nestedScope631(doc,part.index)']:self.assertIn(token,u)
if __name__=='__main__':unittest.main(verbosity=2)
