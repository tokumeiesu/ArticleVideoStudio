"""Independent numerical/source checks, not execution of Dart implementation."""
import io,tarfile,unittest,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Test(unittest.TestCase):
 def test_grid(self):
  x=[0,10];y=[0,20];values=[(0,0),(2,0),(0,4),(2,4)]
  def sample(px,py):
   u=max(0,min(1,(px-x[0])/(x[1]-x[0])));v=max(0,min(1,(py-y[0])/(y[1]-y[0])))
   return tuple(sum(a*b for a,b in zip((q[k] for q in values),((1-u)*(1-v),u*(1-v),(1-u)*v,u*v))) for k in range(2))
  self.assertEqual(sample(5,10),(1,2));self.assertEqual(sample(15,-5),(2,0));self.assertEqual(sample(0,20),(0,4))
 def test_affine_grid(self):
  # Grid rotated 90 degrees, child scaled twofold: local offset (2,0) -> world (0,2) -> child (0,1).
  dx,dy=2,0;world=(-dy,dx);self.assertEqual(tuple(v/2 for v in world),(0,1))
 def test_mirror(self):
  xy=[(-5,-10),(-5,10),(5,-10),(5,10)];v=[(2,4),(0,0),(6,8),(0,0)];pairs=[xy.index((-x,y)) for x,y in xy];self.assertEqual(pairs,[2,3,0,1]);flip=[(-v[j][0],v[j][1]) for j in pairs];avg=[((a+c)/2,(b+d)/2) for (a,b),(c,d) in zip(v,flip)];self.assertEqual(avg,[(-2,6),(0,0),(2,6),(0,0)])
 def test_edge(self):
  xy=[(-5,-10),(-5,10),(5,-10),(5,10)]
  def area(f):
   a,b,c=[xy[i] for i in f];return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
  self.assertEqual([area(f) for f in [(0,1,2),(2,1,3)]],[area(f) for f in [(0,1,3),(3,2,0)]])
 def test_wiring(self):
  lib=ROOT/'Flutter/lib';d=(lib/'puppet_docks.dart').read_text();p=(lib/'puppet_pose606.dart').read_text();k=(lib/'puppet_keys609.dart').read_text();m=(lib/'puppet_mesh610.dart').read_text()
  for token in ['gridControls612','PuppetMirror612.apply','PuppetEdge612.flip','key.write(doc,part.index,next)']:self.assertIn(token,d)
  for token in ['PuppetGridDeformer612.read','spec.apply(grid','patches.addAll(pending)','多重Grid未対応']:self.assertIn(token,p)
  self.assertIn('PuppetGridDeformer612.read(p).coordinateCount',k);self.assertIn('widget.onFlipEdge!',m)
if __name__=='__main__':unittest.main(verbosity=2)
