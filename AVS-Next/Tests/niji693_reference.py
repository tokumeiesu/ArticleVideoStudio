"""Independent static subtree bake algebra and source connection checks.
Does not execute AVS Dart or upstream filters."""
import math, random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

class Tests(unittest.TestCase):
 def test_branch_translations(self):
    r=random.Random(693)
    for _ in range(2400):
        # Independent dense interpolation of the sum along a leaf's ancestor path.
        n=r.randrange(2,9); depths=[r.randrange(1,n+1) for _ in range(3)]
        keys=[[[r.uniform(-50,50) for _ in range(2)] for _ in range(2)] for _ in range(n+3)]
        t=r.random();p=[r.uniform(-100,100),r.uniform(-100,100)]
        for i,d in enumerate(depths):
            ids=[*range(d),n+i]
            original=[p[j]+sum((1-t)*keys[k][0][j]+t*keys[k][1][j] for k in ids) for j in range(2)]
            baked=[p[j]+(1-t)*sum(keys[k][0][j] for k in ids)+t*sum(keys[k][1][j] for k in ids) for j in range(2)]
            self.assertLess(math.dist(original,baked),1e-10)
 def test_nonlinear_composition_needs_between_key_warning(self):
    # The composition of two tangent rotations is nonlinear even if angle keys are linear.
    def rotate(a):return (math.cos(a),math.sin(a))
    a,b=rotate(0),rotate(math.pi)
    expected=rotate(math.pi/2);interpolated=tuple((x+y)/2 for x,y in zip(a,b))
    self.assertGreater(math.dist(expected,interpolated),.99)
 def test_source_connections(self):
    s=(ROOT/'Flutter/lib/puppet_path_bake692.dart').read_text()
    for token in ('Select outermost PathDeformer','PuppetPathNested671.scope(doc,index)','collect(child)','paths.add(p)','pathIds.contains(b[\'node\'])','children.length+paths.length','Static driverless Path required','Multiple parameter interactions unsupported','Bake key pose mismatch','PuppetDocument.parse(candidate.encode())','bs.removeWhere'):
        self.assertIn(token,s)
    self.assertIn('末端Part',(ROOT/'Flutter/lib/puppet_docks.dart').read_text())
if __name__=='__main__':unittest.main()
