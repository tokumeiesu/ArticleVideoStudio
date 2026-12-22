"""Independent filter/driver order reference and production wiring checks (not Dart execution)."""
import math, random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Tests(unittest.TestCase):
 def test_shared_driver_and_order(self):
    rng=random.Random(718);cases=0
    for outer in (False,True):
      for _ in range(500):
        shift=(rng.uniform(-10,10),rng.uniform(-10,10));angle=rng.uniform(-1.4,1.4);c,s=math.cos(angle),math.sin(angle)
        leaves=[(rng.uniform(-20,20),rng.uniform(-20,20)) for _ in range(rng.randrange(2,12))];calls=0
        def advance():
          nonlocal calls
          calls+=1;return c,s
        cs=advance()
        def static(p):return p[0]+shift[0],p[1]+shift[1]
        def dynamic(p):return cs[0]*p[0]-cs[1]*p[1],cs[1]*p[0]+cs[0]*p[1]
        stages=[(False,static),(True,dynamic)]
        if outer: stages.reverse()
        for p in leaves:
          actual=p
          for _,f in sorted(stages,key=lambda x:x[0]):actual=f(actual)
          x,y=p[0]+shift[0],p[1]+shift[1];expected=(c*x-s*y,s*x+c*y)
          self.assertEqual(actual,expected);cases+=1
        self.assertEqual(calls,1)
    print('mixed reference leaf cases:',cases)
 def test_source_connections(self):
    lib=ROOT/'Flutter/lib'
    nested=(lib/'puppet_path_nested671.dart').read_text();pose=(lib/'puppet_pose606.dart').read_text();physics=(lib/'puppet_physics639.dart').read_text();gui=(lib/'puppet_docks.dart').read_text()
    self.assertIn('if(++drivers>PuppetPathPhysics690.driverLimit719)return false',nested)
    self.assertIn("p.raw['physics_only']==true",nested)
    self.assertIn('PuppetPathMotion690(PuppetPathPhysics690.read(p),spec.points)',nested)
    self.assertLess(nested.index('delta=pathPhysics690(path,delta)'),nested.index('void applyLeaf'))
    self.assertIn("offsets.containsKey(p.index)||(pathPhysics690!=null&&p.raw['physics']!=null)",pose)
    self.assertIn('mixedPose708(doc,posed,top,offsets,pathPhysics690:pathPhysics690,affine723:pathAffine666)',pose)
    self.assertIn('mixedScope708(doc,part.index))||_paths690.length>=PuppetPathPhysics690.driverLimit719',physics)
    self.assertIn('mixedScope708(next,part.index)',gui)
    self.assertIn('if(result.unsupported>0)throw',physics)
    self.assertIn('restore650(before);rolledBack730=true',physics)
if __name__=='__main__':unittest.main(verbosity=2)
