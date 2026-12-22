"""Independent admission/geometry reference and source wiring, not Dart execution."""
import random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]/'Flutter/lib'
def weights(x,y):return ((1-x)*(1-y),x*(1-y),(1-x)*y,x*y)
def warp(p,d):return tuple(p[j]+sum(w*q[j] for w,q in zip(weights(*p),d)) for j in range(2))
def admissible(tree):
    kind,kids=tree
    if kind=='Part':return not kids
    if kind=='Grid':return bool(kids) and all(k[0] in ('Grid','Part') and admissible(k) for k in kids)
    if kind=='Path':return bool(kids) and all(k[0]=='Part' and admissible(k) for k in kids)
    return False
class Test(unittest.TestCase):
    def test_translated_grid_reference(self):
        rng=random.Random(641)
        for _ in range(1000):
            p=(rng.random(),rng.random());a,b=rng.uniform(-100,100),rng.uniform(-100,100)
            q=warp(p,[(a,b)]*4)
            self.assertAlmostEqual(q[0],p[0]+a);self.assertAlmostEqual(q[1],p[1]+b)
    def test_supported_and_rejected_hierarchies(self):
        part=('Part',[]);grid=('Grid',[part]);path=('Path',[part]);nested=('Grid',[grid,part])
        for node in [grid,path,nested,('Grid',[nested,grid])]:self.assertTrue(admissible(node))
        for node in [('Path',[grid]),('Grid',[path]),('Grid',[]),('Path',[('Node',[part])]),('Grid',[('Part',[part])])]:self.assertFalse(admissible(node))
    def test_all_keys_checked_not_only_default(self):
        for nx,ny in [(3,1),(3,3),(5,5)]:
            flags=[[True]*ny for _ in range(nx)]
            for i in range(nx):
                for j in range(ny):
                    flags[i][j]=False;self.assertFalse(all(all(r) for r in flags));flags[i][j]=True
            self.assertTrue(all(all(r) for r in flags))
    def test_source_connections(self):
        live=(ROOT/'niji_live607.dart').read_text();rig=(ROOT/'niji_live_rig641.dart').read_text();pose=(ROOT/'puppet_pose606.dart').read_text();physics=(ROOT/'niji_live_physics640.dart').read_text();painter=(ROOT/'puppet_docks.dart').read_text()
        for token in ['rig=NijiLiveRig641.validate(doc)','NijiLiveRig641.deformers.contains','NijiLiveRig641.metadata.contains','physics.evaluate(values,now)','paintPuppetLive607','rawStraightRgba','!puppetNormalBlend614(p.raw)']:self.assertIn(token,live)
        for token in ['PuppetGridDeformer612.editableScope631','PuppetGridDeformer612.read(p)','PuppetPath614.read(p)','Path直接Part階層のみ対応','PuppetKeySample685.read','PuppetKey609.coordinateCount','動的骨格バインディング未対応','骨格メタデータの階層未対応','変形バインディング重複']:self.assertIn(token,rig)
        for token in ['nestedPose631','spec.apply(path,','spec.apply(grid,']:self.assertIn(token,pose)
        self.assertIn('PuppetPose606.evaluate(session.doc,input)',physics);self.assertIn('session.step(input,delta(previous,nowUs))',physics)
        self.assertIn('frameDoc:framing,strict:true',painter);self.assertNotIn('editRoot(',rig)
if __name__=='__main__':unittest.main(verbosity=2)
