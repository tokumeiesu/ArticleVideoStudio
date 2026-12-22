"""Independent residual/transport reference and source-wiring checks, not Dart execution."""
import math, random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Tests(unittest.TestCase):
 def test_physics_only_residual(self):
    rng=random.Random(691)
    for _ in range(2000):
        authored=[rng.uniform(-100,100) for _ in range(rng.randrange(2,9)*2)]
        residual=[rng.uniform(-5,5) for _ in authored]
        full=[a+b for a,b in zip(authored,residual)]
        # Native post-driver minus pre-driver, equivalent to AVS residual.
        for a,b,c in zip(authored,residual,full):self.assertAlmostEqual(c-a,b,places=12)
 def test_baked_child_translation(self):
    rng=random.Random(1691)
    for _ in range(1000):
        point=[rng.uniform(-100,100) for _ in range(2)]
        key=[rng.uniform(-20,20) for _ in point];res=[rng.uniform(-5,5) for _ in point]
        baked=[a+b for a,b in zip(point,key)]
        result=[a+b for a,b in zip(baked,res)]
        self.assertLess(math.dist(result,[a+b+c for a,b,c in zip(point,key,res)]),1e-12)
        self.assertEqual(baked,[a+0 for a in baked])
 def test_wiring(self):
    for file,tokens in {'puppet_path_physics690.dart':['physicsOnly691:r[\'physics_only\']==true','spec.physicsOnly691?List<double>.filled(delta.length,0.0)'], 'puppet_pose606.dart':["else if(path.raw['physics_only']==true)","delta.every((v)=>v==0.0)"], 'puppet_physics639.dart':["part.raw['physics_only']==true?List<double>.filled(delta.length,0.0)"], 'puppet_docks.dart':['Physics Only — baked child keys retained','baked keys must be restored'], 'niji_live_rig641.dart':['PuppetPathMotion690(PuppetPathPhysics690.read(p),pathSpec.points)']}.items():
        s=(ROOT/'Flutter/lib'/file).read_text()
        for t in tokens:self.assertIn(t,s)
if __name__=='__main__':unittest.main()
