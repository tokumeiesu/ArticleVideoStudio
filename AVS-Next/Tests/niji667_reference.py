"""Independent reference for reusable curve evaluation and rigid curved Path.
This does not execute Dart, Rust or GPU code.
"""
import math, random, unittest
from pathlib import Path
from niji614_reference import bez, transport
from niji616_reference import spline
from niji666_reference import apply, inv, mul, rigid
ROOT=Path(__file__).resolve().parents[1]
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def add(a,b):return tuple(x+y for x,y in zip(a,b))
def scale(a,k):return tuple(x*k for x in a)
def direction(d,fallback=(1,0)):
 n=sum(x*x for x in d);return scale(d,1/math.sqrt(n)) if n>1e-8 else fallback
class Workspace:
 def __init__(self,p,s):
  self.p=tuple(p);self.buf=[None]*len(p);self.d=[scale(sub(b,a),len(p)-1) for a,b in zip(p,p[1:])];self.co=[]
  if s and len(p)>2:
   for i in range(len(p)-1):
    a,b,c,d=[p[j] for j in (max(0,i-1),i,i+1,min(len(p)-1,i+2))]
    self.co.append((scale(b,2),sub(c,a),sub(add(sub(scale(a,2),scale(b,5)),scale(c,4)),d),add(sub(add(scale(a,-1),scale(b,3)),scale(c,3)),d)))
 def b(self,p,t):
  self.buf[:len(p)]=p
  for n in range(len(p)-1,0,-1):
   for i in range(n):self.buf[i]=add(scale(self.buf[i],1-t),scale(self.buf[i+1],t))
  return self.buf[0]
 def segment(self,t):
  seg=max(0,min(1,t))*(len(self.p)-1);i=min(len(self.p)-2,int(seg));return self.co[i],seg-i
 def pos(self,t):
  if not self.co:return self.b(self.p,t)
  (a,b,c,d),u=self.segment(t);return scale(add(add(add(a,scale(b,u)),scale(c,u*u)),scale(d,u*u*u)),.5)
 def tangent(self,t,fallback=(1,0)):
  if not self.co:return direction(self.b(self.d,t),fallback)
  (_,b,c,d),u=self.segment(t);return direction(scale(add(add(b,scale(c,2*u)),scale(d,3*u*u)),.5),fallback)
def fit(a,b):
 end=max(range(1,len(a)),key=lambda i:math.dist(a[i],a[0]));la,lb=math.dist(a[0],a[end]),math.dist(b[0],b[end]);
 if min(la,lb)<=1e-4 or abs(la-lb)>1e-10*la:return None
 m=rigid([a[0],a[end]],[b[0],b[end]])
 if any(math.dist(apply(m,p),q)>1e-10*la for p,q in zip(a,b)):return None
 return m
class Test(unittest.TestCase):
 def test_workspace_repeated_interleaved_position_and_tangent(self):
  rng=random.Random(667)
  for _ in range(1200):
   p=[(rng.uniform(-100,100),rng.uniform(-100,100)) for _ in range(rng.randint(2,8))];s=rng.choice([True,False]);w=Workspace(p,s)
   for t in (0,1,rng.random(),rng.random(),0,1):
    e=spline(p,t) if s else bez(p,t);d=spline(p,t,True) if s else bez(w.d,t)
    self.assertLess(math.dist(w.pos(t),e),1e-10);self.assertLess(math.dist(w.tangent(t),direction(d)),1e-10);self.assertLess(math.dist(w.pos(t),e),1e-10)
  for s in (False,True):
   w=Workspace([(3,4)]*8,s);self.assertEqual(w.tangent(.5,(0,1)),(0,1))
 def test_rigid_curves_and_nonrigid_rejection(self):
  rng=random.Random(1667)
  for _ in range(1000):
   a=[(rng.uniform(-20,20),rng.uniform(-20,20)) for _ in range(rng.randint(3,8))];theta=rng.uniform(-math.pi,math.pi);c,s=math.cos(theta),math.sin(theta);m=[c,s,-s,c,7,-3];b=[apply(m,p) for p in a];f=fit(a,b);self.assertIsNotNone(f)
   for spline_mode in (False,True):
    x,y=Workspace(a,spline_mode),Workspace(b,spline_mode)
    for t in (0,rng.random(),1):
     q=(rng.uniform(-20,20),rng.uniform(-20,20));u=x.tangent(t);v=y.tangent(t,u);self.assertLess(math.dist(transport(q,x.pos(t),y.pos(t),u,v),apply(f,q)),1e-8)
   edited=list(b);edited[1]=add(edited[1],(.05,.1));self.assertIsNone(fit(a,edited));self.assertIsNone(fit(a,[scale(p,1.1) for p in a]));self.assertIsNone(fit(a,[(-x,y) for x,y in a]))
 def test_cached_space_determinant(self):
  rng=random.Random(2667)
  for _ in range(1000):
   def matrix():return [rng.uniform(.5,2),rng.uniform(-.2,.2),rng.uniform(-.2,.2),rng.uniform(.5,2),rng.uniform(-30,30),rng.uniform(-30,30)]
   a,b=matrix(),matrix();det=b[0]*b[3]-b[1]*b[2]
   for _ in range(4):
    p=(rng.uniform(-20,20),rng.uniform(-20,20));x,y=sub(apply(a,p),(b[4],b[5]));r=((b[3]*x-b[2]*y)/det,(-b[1]*x+b[0]*y)/det);self.assertLess(math.dist(r,apply(inv(b),apply(a,p))),1e-10)
 def test_wiring(self):
  p=(ROOT/'Flutter/lib/puppet_path614.dart').read_text();q=(ROOT/'Flutter/lib/puppet_pose606.dart').read_text();g=(ROOT/'Flutter/lib/puppet_mesh653.dart').read_text()
  for t in ('evaluator:evaluator','evaluator.position(t),evaluator.direction(t,u)','_scratch[i]=p[i]','_segments=spline','toChild.map','_PathSpace667','distance>1e-10*la'):self.assertIn(t,p)
  self.assertIn('spec.worldAffine666(path,child,delta)',q);self.assertIn('pathAffineChecked666',g)
if __name__=='__main__':unittest.main(verbosity=2)
