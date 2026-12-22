"""Independent Spline math + source wiring checks; not execution of Dart."""
import unittest, math
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]/'Flutter/lib'
def spline(points,t,derivative=False):
 n=len(points);s=max(0,min(1,t))*(n-1);i=min(n-2,int(s));u=s-i
 if n==2:return tuple(b-a if derivative else a+(b-a)*u for a,b in zip(*points))
 p0,p1,p2,p3=(points[j] for j in (max(0,i-1),i,i+1,min(n-1,i+2)))
 out=[]
 for a,b,c,d in zip(p0,p1,p2,p3):
  A=2*b;B=c-a;C=2*a-5*b+4*c-d;D=-a+3*b-3*c+d
  out.append(.5*(B+2*C*u+3*D*u*u if derivative else A+B*u+C*u*u+D*u*u*u))
 return tuple(out)
class Test(unittest.TestCase):
 def test_knots_and_end(self):
  p=[(0,0),(2,4),(4,0),(8,1)]
  for i,pt in enumerate(p):self.assertEqual(spline(p,i/3),pt)
  self.assertLess(math.dist(spline(p,1-1e-8),p[-1]),1e-6)
 def test_tangent(self):
  p=[(0,0),(2,4),(4,0),(8,1)]
  for t in (.1,.45,.7,.95):
   a,b=spline(p,t-1e-6),spline(p,t+1e-6);d=spline(p,t,True)
   for x,y,z in zip(a,b,d):self.assertAlmostEqual((y-x)/2e-6,z*3,places=5)
 def test_translation_and_two_points(self):
  p=[(0,0),(2,4),(4,0)];q=[(x+3,y-7) for x,y in p]
  for t in (0,.25,.5,.75,1):
   a,b=spline(p,t),spline(q,t);self.assertEqual((b[0]-a[0],b[1]-a[1]),(3,-7))
  self.assertEqual(spline([(1,2),(5,6)],.5),(3,4))
 def test_wiring(self):
  d=(ROOT/'puppet_document.dart').read_text();u=(ROOT/'puppet_docks.dart').read_text();p=(ROOT/'puppet_path614.dart').read_text()
  for token in ['wrapPath616','changePathCurve616',"'curve_type':spline?1:0","'vertices':pts","'children':[child]"]:self.assertIn(token,d)
  for token in ['doc.wrapPath616','doc.changePathCurve616','spline:spec.spline','widget.spline']:self.assertIn(token,u)
  for token in ['splineSegment','spline:spline',"type==1||type=='Spline'"]:self.assertIn(token,p)
if __name__=='__main__':unittest.main(verbosity=2)
