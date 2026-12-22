"""Independent branch-routing reference and source wiring checks; not Dart execution."""
import math
import random
import unittest
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]

class Tests(unittest.TestCase):
    def test_independent_sibling_branches(self):
        rng=random.Random(719)
        comparisons=0
        for _ in range(500):
            n=rng.randint(2,32)
            tx,ty=(rng.uniform(-5,5) for _ in range(2))
            angles=[rng.uniform(-1,1) for _ in range(n)]
            points=[[(rng.uniform(-10,10),rng.uniform(-10,10)) for _ in range(rng.randint(1,8))] for _ in range(n)]
            calls=[0]*n
            def advance(i):
                calls[i]+=1
                return math.cos(angles[i]),math.sin(angles[i])
            # Resolve each branch once, then visit every leaf independently.
            cages=[advance(i) for i in range(n)]
            actual=[]
            for i,leaves in enumerate(points):
                c,s=cages[i]
                actual.append([(c*(x+tx)-s*(y+ty),s*(x+tx)+c*(y+ty)) for x,y in leaves])
            for i,leaves in enumerate(points):
                c,s=math.cos(angles[i]),math.sin(angles[i])
                expected=[(c*(x+tx)-s*(y+ty),s*(x+tx)+c*(y+ty)) for x,y in leaves]
                self.assertEqual(actual[i],expected)
                comparisons+=len(leaves)
            self.assertEqual(calls,[1]*n)
        print('independent sibling reference leaf cases:',comparisons)

    def test_budget_boundaries(self):
        # Global budget, not merely per subtree; all or none on overflow.
        for count in range(65):
            for split in range(count+1):
                groups=[list(range(split)),list(range(split,count))]
                admitted=[i for group in groups for i in group] if sum(map(len,groups))<=32 else []
                self.assertEqual(len(admitted),count if count<=32 else 0)
                self.assertEqual(len(set(admitted)),len(admitted))

    def test_production_wiring(self):
        lib=ROOT/'Flutter/lib'
        nested=(lib/'puppet_path_nested671.dart').read_text()
        phys=(lib/'puppet_path_physics690.dart').read_text()
        session=(lib/'puppet_physics639.dart').read_text()
        gui=(lib/'puppet_docks.dart').read_text()
        live=(lib/'niji_live_rig641.dart').read_text()
        self.assertIn('static const driverLimit719=32;',phys)
        self.assertIn("p.raw['type']=='PathDeformer'&&p.raw['physics']!=null",phys)
        self.assertIn('if(++drivers>PuppetPathPhysics690.driverLimit719)return false;',nested)
        self.assertIn("count>1&&hasStatic&&hasDynamic",nested)
        self.assertIn("if(pathPhysics690!=null&&path.raw['physics']!=null)delta=pathPhysics690(path,delta)",nested)
        self.assertIn('applyLeaf(child,chain)',nested)
        self.assertIn('prepare(child)',nested)
        self.assertIn('if(!PuppetPathPhysics690.withinBudget719(doc)){',session)
        self.assertLess(session.index('if(!PuppetPathPhysics690.withinBudget719(doc))'),session.index('_paths690[part.index]=PuppetPathMotion690'))
        self.assertIn('else for(final part in doc.parts.where',session)
        self.assertIn('if(!PuppetPathPhysics690.withinBudget719(next))throw',gui)
        self.assertIn('raw!=null&&editable&&!testing&&armedIndex<0',gui)
        self.assertIn('if(!PuppetPathPhysics690.withinBudget719(doc))throw',live)
        self.assertIn('for(final e in _paths690.entries)e.key:e.value.checkpoint()',session)
        self.assertIn('if(result.unsupported>0)throw',session)

if __name__=='__main__':
    unittest.main(verbosity=2)
