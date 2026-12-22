"""Independent math and source wiring, not execution of AVS Dart."""
import math,random,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Tests(unittest.TestCase):
 def test_translation_bake(self):
    r=random.Random(692)
    for _ in range(2000):
        p=r.uniform(-100,100); a,b,c,d=[r.uniform(-50,50) for i in range(4)];t=r.random()
        original=p+(1-t)*a+t*b+(1-t)*c+t*d
        baked=p+(1-t)*(a+c)+t*(b+d)
        self.assertAlmostEqual(original,baked,places=10)
 def test_nonlinear_bake_is_approximation(self):
    # A rotating tangent frame cannot generally be baked exactly between keys.
    a,b=0,math.pi/2; t=.5
    native=(math.cos(a+(b-a)*t),math.sin(a+(b-a)*t))
    baked=((math.cos(a)+math.cos(b))/2,(math.sin(a)+math.sin(b))/2)
    self.assertGreater(math.dist(native,baked),.2)
 def test_connections_and_protection(self):
    s=(ROOT/'Flutter/lib/puppet_path_bake692.dart').read_text()
    for t in ('Static driverless Path required','Multiple parameter interactions unsupported','Animated ancestors unsupported','Mixed interpolation modes unsupported','PuppetPose606.evaluate','bs.removeWhere','vertexOffsets','PuppetDocument.parse(candidate.encode())','probes(xs)','probes(ys)'):self.assertIn(t,s)
    u=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()
    for t in ('PuppetPathBake692.bake(doc,index)','PuppetPathBake692.allowed(doc,part.index)','Apply Deform to Children','Path焼き込み対象が変更されました'):self.assertIn(t,u)
if __name__=='__main__':unittest.main()
