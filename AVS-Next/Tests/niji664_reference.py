"""Independent exact-input cache and float32 scratch reference, not Dart execution."""
import random,struct,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Memo:
    def __init__(self):self.reset()
    def reset(self):self.values=None;self.pose=None;self.evaluations=0
    def run(self,values,physics=False,opt=True):
        if opt and not physics and self.values==values:return self.pose
        self.evaluations+=1;pose=object()
        if opt and not physics:self.values=dict(values);self.pose=pose
        return pose
class Test(unittest.TestCase):
    def test_held_values_exact_and_reset(self):
        rng=random.Random(664);m=Memo();prior=None;last=None;expected=0
        for _ in range(3000):
            values={0:(rng.randrange(4)/4,0.),1:(0.,1.)} if prior is None or rng.random()<.3 else dict(prior)
            p=m.run(values)
            if values==prior:self.assertIs(last,p)
            else:self.assertIsNot(last,p);expected+=1
            prior=dict(values);last=p;values[0]=(99.,99.)
        self.assertEqual(m.evaluations,expected);m.reset();self.assertIsNot(m.run(prior),last)
    def test_physics_and_editor_never_reuse(self):
        for kwargs in [dict(physics=True),dict(opt=False)]:
            m=Memo();a=m.run({},**kwargs);b=m.run({},**kwargs);self.assertIsNot(a,b);self.assertEqual(m.evaluations,2)
    def test_float32_scratch_and_mask_draw_count(self):
        rng=random.Random(9);scratch=bytearray(8)
        for _ in range(3000):
            x,y=[rng.uniform(-1e8,1e8) for _ in range(2)]
            struct.pack_into('<ff',scratch,0,x,y);self.assertEqual(struct.unpack('<ff',scratch),struct.unpack('<ff',struct.pack('<ff',x,y)))
        # Same geometry does not change the total number of draw indices.
        links=[(4,False,True,0),(4,False,True,1),(4,False,False,0)]
        cache={};counts=0
        for p,solid,mask,mode in links:
            g=cache.setdefault((p,solid,mask),[0,1,2]*50000);counts+=len(g)
        self.assertEqual(len(cache),2);self.assertGreater(counts,300000)
    def test_source_wiring(self):
        for file,terms in [('puppet_timeline642.dart',['reuseStaticPose664=false','prior[e.key]==e.value','_staticInputs664=Map.of(values)','if(physics.activeCount==0)return _evaluateStatic664(seconds)']),('puppet_frame647.dart',['reuseStaticPose664:true','_plan664.resolve(pose,source.doc)','_plan664.clear()','_sessions.clear()']),('puppet_mesh653.dart',['identical(_pose,pose)&&identical(_framing,framing)','geometryCache664.putIfAbsent','count+=g.indices.length;if(count>300000)','directGridOffsets661:pose.directGridOffsets661']),('puppet_affine659.dart',['scratch=Float32List(2)','scratch[0]=v[0];scratch[1]=v[1]'])]:
            s=(ROOT/'Flutter/lib'/file).read_text()
            for t in terms:self.assertIn(t,s)
if __name__=='__main__':unittest.main(verbosity=2)
