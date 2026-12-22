"""Independent transaction model and integration checks (not Dart execution)."""
import unittest,random,copy
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Tests(unittest.TestCase):
    def test_rollback_matches_uninterrupted(self):
        rng=random.Random(730);cases=0
        for count in (1,2,8,32):
            states=[(0.,0.) for _ in range(count)];outputs={}
            def advance(i,dt):
                x,v=states[i];v+=(-x*.3+1)*dt;states[i]=(x+v*dt,v);outputs[i]=states[i][0]
            for _ in range(256):
                dt=rng.uniform(0,.05);before=copy.deepcopy((states,outputs));bad=rng.randrange(count)
                for i in range(bad+1):advance(i,dt)
                states,outputs=copy.deepcopy(before)
                self.assertEqual((states,outputs),before)
                for i in range(count):advance(i,dt)
                expected=[(x+(v+(-x*.3+1)*dt)*dt,v+(-x*.3+1)*dt) for x,v in before[0]]
                self.assertEqual(states,expected);cases+=1
        print('rollback/retry reference cases',cases)
    def test_source_integration(self):
        lib=ROOT/'Flutter/lib';s=(lib/'puppet_physics639.dart').read_text();gui=(lib/'puppet_docks.dart').read_text()
        self.assertLess(s.index('final before=_snapshot730()'),s.index('for(final layer in schedule.layers)'))
        self.assertIn('restore650(before);rolledBack730=true',s)
        self.assertEqual(s.count("return reject730('$e');"),2)
        self.assertIn('if(input.unsupported>0)return reject730',s)
        self.assertIn('if(!session.rolledBack730)sample=candidate',gui)
        self.assertIn("testing&&doc.parts.any((p)=>p.raw['type']=='SimplePhysics'||(p.raw['type']=='PathDeformer'&&p.raw['physics']!=null))?_PuppetPhysicsCanvas638",gui)
        self.assertIn('if(runtimeIssues.isNotEmpty)throw StateError',s)
        self.assertIn('final input=PuppetPose606.evaluate(doc,base)',s)
        self.assertIn('outputs=next;return allowGpuSkin737?currentPose690(base):pose',s)
        self.assertIn('allowGpuSkin737:allowGpuSkin737,pathPhysics690:',s)
        self.assertIn('runtimeIssues.addAll(previous)',s)
if __name__=='__main__':unittest.main(verbosity=2)
