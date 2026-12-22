"""Reference/structure checks against uploaded nijigenerate; not Dart execution."""
import unittest, zipfile, re, math, random
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
CODE=(ROOT/'Flutter/lib/puppet_bone625.dart').read_text()
UI=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()
with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
    UP=z.read('nijigenerate-main/source/nijigenerate/ext/nodes/exdepthbone.d').decode()
class Tests(unittest.TestCase):
    def test_template_names_and_topology(self):
        names=re.findall(r'ngCreateDepthBone\([^,]+, "([^"]+)"',UP[UP.index('void ngAddStandardDepthSkeleton'):])
        self.assertEqual(len(names),19);self.assertEqual(len(set(names)),19)
        for name in names:
            if name.endswith(('.L','.R')):self.assertIn("make('"+name[:-1]+"$side'",CODE)
            else:self.assertIn("make('"+name+"'",CODE)
        for token in ["make('Head',neck,0,.16,0,.06)","make('Chest',spine,0,.34,0,.22)","make('Thigh.$side',pelvis,sign*.08,.58,sign*.12,.76)","make('Hand.$side',fore,sign*.31,.58,sign*.33,.64)","foot['lockToRoot']=true","head['allowParentToTargets']=false"]:self.assertIn(token,CODE)
    def test_native_fields(self):
        for field in ['boneId','restHead','restTail','restRoll','hingeAxis','lockRotation','lockTranslation','allowParentToTargets','bindings','target','targetKind','sourceBoneUuids','sourceSettings','influenceRule','maxInfluences','radiusScale','minimumRadius','falloff','bone','weight','depthOffset','depthScale','rotation']:
            self.assertIn('putKey("'+field+'")',UP);self.assertIn("'"+field+"'",CODE)
    def test_inverse_planar_reference(self):
        rng=random.Random(625)
        for _ in range(500):
            r=rng.uniform(-math.pi,math.pi);sx=rng.uniform(.1,3);sy=rng.uniform(.1,3);a=math.cos(r)*sx;b=math.sin(r)*sx;c=-math.sin(r)*sy;d=math.cos(r)*sy;tx=rng.uniform(-500,500);ty=rng.uniform(-500,500);x=rng.uniform(-500,500);y=rng.uniform(-500,500);det=a*d-b*c
            u=(d*(x-tx)-c*(y-ty))/det;v=(-b*(x-tx)+a*(y-ty))/det
            self.assertAlmostEqual(a*u+c*v+tx,x);self.assertAlmostEqual(b*u+d*v+ty,y)
        self.assertIn('(m[3]*a-m[2]*b)/det',CODE)
    def test_link_and_render_guards(self):
        for token in ['rigOf(d,source)!=root','prev.contains(bid)','map.length!=oldSettings.length','map.keys.any','if(ids.isEmpty){list.removeAt(at);}','d.changed(root','d.extensions.isNotEmpty']:self.assertIn(token,CODE)
        for token in ['PuppetBone625.standard','PuppetBone625.link','Drag a DepthBone Here','Add Standard Skeleton','Depth Bone','selectedRig=!strict&&!only','PuppetBone625.head(bone)','save(s,model,folder,next)']:self.assertIn(token,UI)
if __name__=='__main__':unittest.main(verbosity=2)
