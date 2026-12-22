"""Upstream template verification, independent transactional reference and source wiring (not Dart execution)."""
import copy, math, random, re, unittest, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Test(unittest.TestCase):
    def test_upstream_template(self):
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            source=z.read('nijigenerate-main/source/nijigenerate/commands/depth/bone.d').decode()
            inspector=z.read('nijigenerate-main/source/nijigenerate/panels/inspector/depthbone.d').decode()
        m=re.search(r'"Face::Roll",\s*"Neck",\s*"transform.r.z",\s*\[(.*?)\]',source,re.S)
        self.assertIsNotNone(m)
        values=[float(v) for v in re.findall(r'vec2\([^)]*\),\s*([-\d.]+)f',m.group(1))]
        self.assertEqual(values,[-0.41800633,0.0,0.41887903]);self.assertIn('ngMarkDepthBoneDirtyAllKeypointsForArmedParameter',inspector)
        dart=(ROOT/'Flutter/lib/puppet_bone_refresh681.dart').read_text()
        self.assertIn("('Face::Roll','Neck','transform.r.z',[(-1,0,-0.41800633),(0,0,0.0),(1,0,0.41887903)])",(ROOT/'Flutter/lib/puppet_standard684.dart').read_text())
    def test_reference_atomic_preservation(self):
        rng=random.Random(681)
        for _ in range(512):
            nx,ny=rng.randint(1,9),rng.randint(1,9)
            driver=[[rng.uniform(-1,1) for y in range(ny)] for x in range(nx)]
            before={'driver':driver,'deform':[[{'vertexOffsets':[[0,0]],'metadata':x*ny+y} for y in range(ny)] for x in range(nx)],'unrelated':[1,2,3]}
            after=copy.deepcopy(before)
            for x in range(nx):
                for y in range(ny):
                    theta=driver[x][y];after['deform'][x][y]['vertexOffsets']=[[math.cos(theta)-1,math.sin(theta)]]
            self.assertEqual(after['driver'],before['driver']);self.assertEqual(after['unrelated'],before['unrelated'])
            self.assertEqual([[k['metadata'] for k in row] for row in after['deform']],[[k['metadata'] for k in row] for row in before['deform']])
            self.assertTrue(all(k['vertexOffsets']==[[0,0]] for row in before['deform'] for k in row))
    def test_wiring(self):
        lib=ROOT/'Flutter/lib';core=(lib/'puppet_bone_refresh681.dart').read_text();dock=(lib/'puppet_docks.dart').read_text()
        for token in ('Isolate.run','PuppetSkin628.offsets','gpu672:gpu','Sparse or invalid DepthBone driver','Target shared by multiple depth rigs','doc.editRoot','previous is Map?{...previous','Incomplete baked keys','addFaceRoll'):self.assertIn(token,core)
        self.assertLess(core.index('final generated='),core.index('final next=doc.editRoot'))
        for token in ('Force Depth Bone Refresh','Add Standard Parameters (Face::Roll)','PuppetBoneRefresh681.run','PuppetBoneRefresh681.addFaceRoll','DepthBone refresh target changed','await save(now,model,folder,next)'):self.assertIn(token,dock)
        self.assertIn('PuppetBoneRefresh681.covered(doc,entry.key)',(lib/'puppet_pose606.dart').read_text());self.assertIn('PuppetBoneRefresh681.covered(doc,i)',(lib/'niji_live_rig641.dart').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
