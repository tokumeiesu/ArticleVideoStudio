"""Independent static nested-grid arithmetic and source wiring, not Dart execution."""
import unittest,random,math,io,tarfile,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def sample(v,x,y):
    u=max(0,min(1,x));w=max(0,min(1,y));return tuple(sum(q[k]*a for q,a in zip(v,((1-u)*(1-w),u*(1-w),(1-u)*w,u*w))) for k in range(2))
def add(a,b):return tuple(x+y for x,y in zip(a,b))
def propagate(outer,inner,rest):return [add(q,sample(outer,*p)) for p,q in zip(rest,inner)]
class Tests(unittest.TestCase):
    def test_identity_and_translation(self):
        rest=[(0,0),(1,0),(0,1),(1,1)];inner=[(2,-1)]*4
        self.assertEqual(propagate([(0,0)]*4,inner,rest),inner)
        self.assertEqual(propagate([(3,4)]*4,inner,rest),[(5,3)]*4)
    def test_nonuniform(self):
        outer=[(0,0),(10,0),(0,0),(10,0)];rest=[(.25,.25),(.75,.25),(.25,.75),(.75,.75)]
        composed=propagate(outer,[(2,0)]*4,rest);self.assertEqual(composed,[(4.5,0),(9.5,0),(4.5,0),(9.5,0)])
        self.assertEqual(sample(composed,.5,.5),(7,0))
    def test_affine_and_chain(self):
        rng=random.Random(631);rest=[(0,0),(1,0),(0,1),(1,1)]
        for _ in range(1000):
            a,b,c,d,e,f=[rng.uniform(-100,100) for _ in range(6)]
            outer=[(a*x+b*y+c,d*x+e*y+f) for x,y in rest]
            v=propagate(outer,[(2,3)]*4,rest);v=propagate(v,[(5,7)]*4,rest)
            x,y=rng.random(),rng.random();p=sample(v,x,y)
            self.assertAlmostEqual(p[0],a*x+b*y+c+7);self.assertAlmostEqual(p[1],d*x+e*y+f+10)
    def test_upstream_propagation(self):
        with zipfile.ZipFile('/mnt/data/nijiexpose-main.zip') as z:
            with tarfile.open(fileobj=io.BytesIO(z.read('nijiexpose-main/vendor/nicxlive.tar.gz')),mode='r:gz') as t:
                read=lambda suffix:t.extractfile(next(n for n in t.getnames() if n.endswith(suffix))).read().decode('utf8',errors='replace')
                cpp=read('/core/nodes/grid_deformer.cpp');hpp=read('/core/nodes/grid_deformer.hpp')
                self.assertIn('mustPropagate() const override { return false; }',hpp)
                for token in ['if (child->mustPropagate())','transformAdd(origDeformation, offsetLocal','upsertDeformPreProcessFilter']:
                    self.assertIn(token,cpp)
    def test_wiring(self):
        lib=ROOT/'Flutter/lib';g=(lib/'puppet_grid_deformer612.dart').read_text();p=(lib/'puppet_pose606.dart').read_text();u=(lib/'puppet_docks.dart').read_text();k=(lib/'puppet_keys609.dart').read_text()
        for token in ['nestedScope631','root631','warp631','nestedPose631','wrapOuter631','depth>8','grids<=64',"p.raw['dynamic']==true",'if(!nestedScope631(next,index))']:
            self.assertIn(token,g)
        for token in ['nestedHandled631','nestedPose631(doc,posed,root,offsets)','patches.addAll(leaves)','gridOffsets631']:
            self.assertIn(token,p)
        for token in ['displayPose.gridOffsets631','wrapOuter631(doc,part.index,n)','editableScope631(doc,part.index)']:
            self.assertIn(token,u)
        self.assertIn('editableScope631(doc,part)',k)
if __name__=='__main__':unittest.main(verbosity=2)
