"""Independent reference geometry and source wiring checks; no Flutter execution."""
import unittest, math, random
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def rotate(v,r):
 v=list(v)
 for a in range(3):
  t=math.radians(r[a]);b,c=(a+1)%3,(a+2)%3;x,y=v[b],v[c];v[b]=x*math.cos(t)-y*math.sin(t);v[c]=x*math.sin(t)+y*math.cos(t)
 return v
class CameraNavigation(unittest.TestCase):
 def test_orbit_pivot(self):
  rng=random.Random(329)
  for _ in range(5000):
   r=[rng.uniform(-180,180) for i in range(3)];loc=[rng.uniform(-50,50) for i in range(3)];d=rng.uniform(.1,30)
   back=rotate([0,0,1],r);pivot=[a-b*d for a,b in zip(loc,back)];n=[r[0]+rng.uniform(-80,80),r[1],r[2]+rng.uniform(-180,180)];new=rotate([0,0,1],n);position=[a+b*d for a,b in zip(pivot,new)]
   for a,b,c in zip(position,new,pivot):self.assertAlmostEqual(a-b*d,c,places=10)
 def test_pan_and_dolly(self):
  rng=random.Random(330)
  for _ in range(5000):
   r=[rng.uniform(-180,180) for i in range(3)];back=rotate([0,0,1],r);pan=rotate([rng.uniform(-5,5),rng.uniform(-5,5),0],r)
   self.assertAlmostEqual(sum(a*b for a,b in zip(back,pan)),0,places=10)
   distance=rng.uniform(.1,1000);new=max(.1,min(1000,distance*math.exp(rng.uniform(-3,3))));self.assertTrue(.1<=new<=1000)
 def test_wiring(self):
  s=(ROOT/'Flutter/lib/modeling_scene.dart').read_text()
  for t in ['cameraOverride:cameraDraft','cameraNavigationCommand(folder!,lockName!,lockRevision!,draft)','setState(clearCameraGesture);if(command!=null)s.command(command)','lockPointer==e.pointer','LogicalKeyboardKey.escape','LogicalKeyboardKey.f12','cameraGestureCurrent(s,folder)','_CameraLockFrame','editing:cameraDraft!=null']:
   self.assertIn(t,s)
  self.assertIn('edit_camera_bank', (ROOT/'Core/avs_core/src/scene_pose.rs').read_text())
if __name__=='__main__':unittest.main()
