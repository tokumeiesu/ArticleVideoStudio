"""Independent geometry/reference checks, not a substitute for Flutter tests."""
from math import sin,cos,atan2,pi,hypot
from random import Random
from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[1]
class NavigationReference(unittest.TestCase):
 def test_projected_angle(self):
  rng=Random(328);n=0
  for _ in range(10000):
   ux,uy,vx,vy=(rng.uniform(-65,65) for _ in range(4));det=ux*vy-uy*vx
   if abs(det)<=150:continue
   a=rng.uniform(-pi,pi);x=ux*cos(a)+vx*sin(a);y=uy*cos(a)+vy*sin(a)
   result=atan2((ux*y-uy*x)/det,(x*vy-y*vx)/det)
   self.assertAlmostEqual(atan2(sin(result-a),cos(result-a)),0,places=10);n+=1
  self.assertGreater(n,8000)
 def test_frame(self):
  rng=Random(83)
  for _ in range(1000):
   x,y=rng.uniform(-100,100),rng.uniform(-100,100);unit=rng.uniform(1,100);z=rng.uniform(.5,5)
   pan=(-x*unit*z,y*unit*z);self.assertAlmostEqual(pan[0]+x*unit*z,0);self.assertAlmostEqual(pan[1]-y*unit*z,0)
 def test_shared_transaction(self):
  source=(ROOT/'Flutter/lib/mesh_editor.dart').read_text();nav=(ROOT/'Flutter/lib/mesh_workbench_navigation.dart').read_text();main=(ROOT/'Flutter/lib/main.dart').read_text();docks=(ROOT/'Flutter/lib/modeling_docks.dart').read_text()
  for text in ["startModal('rotate')",'updateModal(origin)','endModal(cancel:!modalValid)','meshWrappedAngle(angle-previous)','itemSidebarOpen=!itemSidebarOpen','meshFrameView(doc,view,viewportSize','kMiddleMouseButton']:
   self.assertIn(text,source)
  self.assertIn('meshRingHit(rings,position)!=null',nav)
  self.assertIn('replace_mesh_placement',main);self.assertIn('openMeshSculpt(context,doc,_view)',docks);self.assertIn('b.save(next,model',docks)
if __name__=='__main__':unittest.main()
