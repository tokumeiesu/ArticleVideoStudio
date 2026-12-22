"""Independent numeric and source wiring checks; not a native execution test."""
import math, random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def rotate(v, r):
 v=list(v)
 for a in range(3):
  t=math.radians(r[a]);b,c=(a+1)%3,(a+2)%3;x,y=v[b],v[c];v[b]=x*math.cos(t)-y*math.sin(t);v[c]=x*math.sin(t)+y*math.cos(t)
 return v
def compose(r,a,d):
 delta=[0.]*3;delta[a]=d
 c,b,e=[rotate(rotate([float(i==j) for j in range(3)],r),delta) for i in range(3)]
 cy=math.hypot(c[0],c[1]);return [math.degrees(x) for x in (math.atan2(b[2],e[2]) if cy>1e-10 else 0,math.atan2(-c[2],cy),math.atan2(c[1],c[0]) if cy>1e-10 else math.atan2(-b[0],b[1]))]
class ObjectTransform(unittest.TestCase):
 def test_world_euler_composition(self):
  rng=random.Random(330)
  for i in range(6000):
   r=[rng.uniform(-180,180) for _ in range(3)];a=i%3;d=rng.uniform(-360,360);v=[rng.uniform(-2,2) for _ in range(3)];delta=[0.]*3;delta[a]=d
   for x,y in zip(rotate(v,compose(r,a,d)),rotate(rotate(v,r),delta)):self.assertAlmostEqual(x,y,places=9)
  for y in [-90,90]:
   for x in [0,45,135]:
    r=[x,y,25];v=[1,2,3];actual=rotate(v,compose(r,2,0));expected=rotate(v,r)
    for a,b in zip(actual,expected):self.assertAlmostEqual(a,b,places=9)
 def test_fixed_projection_displacement(self):
  rng=random.Random(331)
  for _ in range(4000):
   p=[rng.uniform(-10,10) for i in range(3)];center=[rng.uniform(-3,3) for i in range(3)];fit=rng.uniform(.01,3);yaw=rng.uniform(-180,180);pitch=rng.uniform(-90,90);zoom=rng.uniform(.25,1);v=rng.uniform(-3,3)
   def project(p):
    x,y,z=[(a-b)*fit for a,b in zip(p,center)];ya,pi=map(math.radians,[yaw,pitch]);q=x*math.cos(ya)+z*math.sin(ya);w=-x*math.sin(ya)+z*math.cos(ya);return 480+92*zoom*q,270-92*zoom*(y*math.cos(pi)-w*math.sin(pi))
   before=project(p);p[0]+=v;after=project(p);self.assertAlmostEqual(after[0]-before[0],92*zoom*fit*v*math.cos(math.radians(yaw)),places=8)
 def test_transaction_wiring(self):
  scene=(ROOT/'Flutter/lib/modeling_scene.dart').read_text();overlay=(ROOT/'Flutter/lib/scene_object_transform.dart').read_text();core=(ROOT/'Core/avs_core/src/lib.rs').read_text();mesh=(ROOT/'Core/avs_core/src/mesh.rs').read_text();session=(ROOT/'Flutter/lib/project_session.dart').read_text()
  for t in ['sceneGroupPreview(c,tick)','viewFit:currentFit',"'view_fit':currentFit",'draftIdentity!=target?.identity','sceneGroupTransformCommand','SceneObjectTransformOverlay','sceneFocus.requestFocus','Timer(const Duration(milliseconds:100)']:self.assertIn(t,scene)
  for t in ['sceneWorldRotation','meshRingHit(rings','sceneAuxiliaryEdit','widget.onPreview(null,null)','widget.onCommit(cmd)']:self.assertIn(t,overlay)
  branch=core.split('Command::SceneGroupPreview{',1)[1].split('Command::SceneViewFit{',1)[0];self.assertIn('let mut draft=self.project.clone()',branch);self.assertIn('scene_pose::group_edit(&mut draft',branch);self.assertNotIn('self.commit(',branch)
  self.assertIn('view.fit*req.zoom',mesh);self.assertIn('scene_objects(req)?',mesh);self.assertIn("_invoke({...command,'op':'scene_group_preview'",session)
if __name__=='__main__':unittest.main()
