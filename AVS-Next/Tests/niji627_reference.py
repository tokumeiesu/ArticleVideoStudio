"""Math/source reference tests; not Dart runtime tests."""
import math, random, unittest, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
CODE=(ROOT/'Flutter/lib/puppet_skin627.dart').read_text()
UI=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()

def rotate(p,r):
    x,y=p;return (x*math.cos(r)-y*math.sin(r),x*math.sin(r)+y*math.cos(r))
def distance2(p,a,b):
    v=(b[0]-a[0],b[1]-a[1]);w=(p[0]-a[0],p[1]-a[1]);l=sum(x*x for x in v)
    t=max(0,min(1,sum(x*y for x,y in zip(v,w))/l)) if l>=1e-12 else 0
    return sum((x-y*t)**2 for x,y in zip(w,v))
def weights(sc,k):
    ranked=sorted(((i,s) for i,s in sc if s>0 and math.isfinite(s)),key=lambda x:(-x[1],x[0]))[:k]
    total=sum(s for _,s in ranked)
    return [(i,s/total) for i,s in ranked] if total>0 else []
class Tests(unittest.TestCase):
    def test_doc_rule(self):
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            doc=z.read('nijigenerate-main/doc/bone.md').decode()
        for x in ['score = exp(-distanceSq / (sigma * sigma)) * multiplier','deformed3D = Σ (bone.skinMatrix * restPoint3D) * weight']:
            self.assertIn(x,doc)
        self.assertIn('math.exp(-d2/(radius*radius))',CODE)
        self.assertIn('ranked.take(count)',CODE)
    def test_distances(self):
        self.assertEqual(distance2((2,3),(0,0),(0,5)),4)
        self.assertEqual(distance2((2,8),(0,0),(0,5)),13)
        self.assertEqual(distance2((3,4),(0,0),(0,0)),25)
        rng=random.Random(627)
        for _ in range(500):
            p,a,b=[tuple(rng.uniform(-100,100) for _ in range(2)) for _ in range(3)]
            theta=rng.uniform(-math.pi,math.pi)
            self.assertAlmostEqual(distance2(p,a,b),distance2(rotate(p,theta),rotate(a,theta),rotate(b,theta)),places=8)
    def test_weights(self):
        rng=random.Random(627)
        self.assertEqual(weights([(5,2),(2,2),(1,1)],2),[(2,.5),(5,.5)])
        self.assertEqual(weights([(1,0)],2),[])
        for _ in range(500):
            scores=[(i,math.exp(-rng.uniform(0,25))) for i in range(20)]
            k=rng.randint(1,20);w=weights(scores,k)
            self.assertEqual(len(w),k);self.assertAlmostEqual(sum(s for _,s in w),1)
            self.assertEqual([i for i,_ in w],[i for i,_ in sorted(scores,key=lambda x:-x[1])[:k]])
    def test_fk_reference(self):
        # child-only influence still follows parent rotation around origin
        a=(0,100);p=(20,150);r=math.pi/2
        h=rotate(a,r);v=rotate((p[0]-a[0],p[1]-a[1]),r)
        self.assertAlmostEqual(h[0]+v[0],-150);self.assertAlmostEqual(h[1]+v[1],20)
        for fragment in ['posed[pid]!+rotate(a-head[pid]!,angles[pid]!)','angles[pid]!+local',"b.raw['lockRotation']==true",'ws.isNotEmpty']:
            self.assertIn(fragment,CODE)
    def test_connections(self):
        for x in ['PuppetSkin627.write','skinBake627(rig.index)','PuppetPose606.evaluate(next','now.snapshot[\'revision\']!=revision','save(now,model,folder,result)']:
            self.assertIn(x,UI)
        for x in ['key.write(d,target,offsets','!replace','Source Rotation','PuppetDepth619.editable','directScope617']:
            self.assertIn(x,CODE)
if __name__=='__main__':unittest.main(verbosity=2)
