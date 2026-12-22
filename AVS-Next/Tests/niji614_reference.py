"""Independent math and source connection checks, not Dart execution."""
import unittest, math
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]/'Flutter/lib'
def bez(p,t):
 p=list(p)
 while len(p)>1:p=[(a[0]*(1-t)+b[0]*t,a[1]*(1-t)+b[1]*t) for a,b in zip(p,p[1:])]
 return p[0]
def transport(q,a,b,u,v):
 r=(q[0]-a[0],q[1]-a[1]);along=r[0]*u[0]+r[1]*u[1];normal=-r[0]*u[1]+r[1]*u[0]
 return b[0]+v[0]*along-v[1]*normal,b[1]+v[1]*along+v[0]*normal
class Test(unittest.TestCase):
 def test_bezier(self):
  p=[(0,0),(2,4),(4,0)];self.assertEqual(bez(p,.5),(2,2));self.assertEqual(bez(p,0),p[0]);self.assertEqual(bez(p,1),p[-1]);self.assertEqual(bez([(x+3,y+4) for x,y in p],.5),(5,6))
 def test_transport(self):
  self.assertEqual(transport((2,3),(1,0),(4,4),(1,0),(1,0)),(5,7));self.assertEqual(transport((2,3),(1,0),(0,1),(1,0),(0,1)),(-3,2));self.assertEqual(transport((2,3),(1,0),(1,0),(1,0),(1,0)),(2,3))
 def test_world_frame(self):
  world=[(-20,-10),(80,30)];w,h=600,400;cx=(world[0][0]+world[1][0])/2;cy=(world[0][1]+world[1][1])/2;s=min((w-20)/100,(h-20)/40);self.assertAlmostEqual((cx-cx)*s+w/2,300);self.assertAlmostEqual((cy-cy)*s+h/2,200);self.assertAlmostEqual(((5-cx)*s-(2-cx)*s)/s,3)
 def test_connections(self):
  d=(ROOT/'puppet_docks.dart').read_text();p=(ROOT/'puppet_pose606.dart').read_text();k=(ROOT/'puppet_keys609.dart').read_text();m=(ROOT/'puppet_mesh610.dart').read_text();live=(ROOT/'niji_live607.dart').read_text()
  for token in ['pathCanvas614','pathControls614','scenePainter:_PuppetWirePainter','exclude:part.index','key.write(doc,part.index,next)','puppetNormalBlend614']:self.assertIn(token,d)
  for token in ['spec.apply(path,doc.parts[path.index]','Pathプレビュー頂点上限','PuppetPath614.read(target)']:self.assertIn(token,p)
  self.assertIn('PuppetPath614.read(p).coordinateCount',k);self.assertIn('foregroundPainter:_MeshPaint610',m);self.assertIn('!puppetNormalBlend614(p.raw)',live)
if __name__=='__main__':unittest.main(verbosity=2)
