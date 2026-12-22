"""Independent Path transport and GPU affine reference; not Dart/GPU execution."""
import math, random, struct, unittest
from pathlib import Path
from niji614_reference import transport, bez
from niji616_reference import spline
ROOT=Path(__file__).resolve().parents[1]
def mul(a,b):
 return [a[0]*b[0]+a[2]*b[1],a[1]*b[0]+a[3]*b[1],a[0]*b[2]+a[2]*b[3],a[1]*b[2]+a[3]*b[3],a[0]*b[4]+a[2]*b[5]+a[4],a[1]*b[4]+a[3]*b[5]+a[5]]
def inv(m):
 a,b,c,d,x,y=m;k=a*d-b*c;return [d/k,-b/k,-c/k,a/k,(c*y-d*x)/k,(b*x-a*y)/k]
def apply(m,p):return (m[0]*p[0]+m[2]*p[1]+m[4],m[1]*p[0]+m[3]*p[1]+m[5])
def f(x):return struct.unpack('<f',struct.pack('<f',x))[0]
def unit(a,b):
 n=math.dist(a,b);return ((b[0]-a[0])/n,(b[1]-a[1])/n)
def rigid(a,b):
 u,v=unit(*a),unit(*b);c=u[0]*v[0]+u[1]*v[1];s=u[0]*v[1]-u[1]*v[0]
 return [c,s,-s,c,b[0][0]-c*a[0][0]+s*a[0][1],b[0][1]-s*a[0][0]-c*a[0][1]]
class Test(unittest.TestCase):
 def test_equal_length_transport_and_projection(self):
  rng=random.Random(666)
  for _ in range(2000):
   a=[(rng.uniform(-8,8),rng.uniform(-8,8)),(rng.uniform(10,20),rng.uniform(10,20))];theta=rng.uniform(-math.pi,math.pi);c,s=math.cos(theta),math.sin(theta)
   b=[apply([c,s,-s,c,3,-4],p) for p in a]
   def mat():
    t=rng.uniform(-1,1);x=rng.uniform(.5,2);y=rng.uniform(.5,2);return [math.cos(t)*x,math.sin(t)*x,-math.sin(t)*y,math.cos(t)*y,rng.uniform(-5,5),rng.uniform(-5,5)]
   g,m=mat(),mat();world=mul(g,mul(rigid(a,b),mul(inv(g),m)));u,v=unit(*a),unit(*b)
   ox,oy=rng.uniform(-20,20),rng.uniform(-20,20);origin=apply(world,(ox,oy));scale=5
   rows=list(map(f,[world[0]*scale/384,world[2]*scale/384,origin[0]*scale/384,-world[1]*scale/216,-world[3]*scale/216,-origin[1]*scale/216]))
   for t in (0,rng.random(),1):
    p=(rng.uniform(-20,20),rng.uniform(-20,20));q=apply(inv(g),apply(m,p));expected=apply(g,transport(q,bez(a,t),bez(b,t),u,v));self.assertLess(math.dist(expected,apply(world,p)),1e-10)
    x,y=f(p[0]-ox),f(p[1]-oy);gpu=(rows[0]*x+rows[1]*y+rows[2],rows[3]*x+rows[4]*y+rows[5]);self.assertLess(math.dist(gpu,(expected[0]*scale/384,-expected[1]*scale/216)),5e-6)
 def test_curved_translation_and_length_change(self):
  a=[(0,0),(2,7),(5,-3),(8,1)];b=[(x+3,y-4) for x,y in a]
  for curve in (bez,spline):
   for i in range(101):
    t=i/100;u=curve(a,t);v=curve(b,t);self.assertLess(math.dist(v,(u[0]+3,u[1]-4)),1e-10)
  # Stretch is not rigid: different rest t yield different translation.
  self.assertNotEqual(transport((2,1),(0,0),(0,0),(1,0),(1,0)),transport((2,1),(1,0),(2,0),(1,0),(1,0)))
 def test_rest_key_and_cache(self):
  from collections import OrderedDict
  cache=OrderedDict();count=0
  def get(key,n):
   nonlocal count
   if key in cache:cache.move_to_end(key);return cache[key]
   val=tuple(range(n));count+=1
   if n<=16000:
    while cache and (len(cache)>=16 or sum(map(len,cache.values()))+n>16000):cache.popitem(last=False)
    cache[key]=val
   return val
  key=(0,2,-10,0,10,0,1,0,0,1,0,0,1,0,0,1,0,0,-1,-1,1,1)
  a=get(key,2);self.assertIs(a,get(tuple(key),2));self.assertEqual(count,1)
  for i in range(len(key)):
   edited=key[:i]+(key[i]+.1,)+key[i+1:];self.assertIsNot(a,get(edited,1000))
  self.assertLessEqual(len(cache),16);self.assertLessEqual(sum(map(len,cache.values())),16000)
 def test_wiring(self):
  for name,tokens in [('puppet_path614.dart',['restFrames666(basePath,base)','_restCache666.length>=16','_restVertices666+frames.length>16000','worldAffine666','(la-lb).abs()>1e-10*la']),('puppet_pose606.dart',['patches.addAll(pending)','spec.worldAffine666(path,child,delta)','pathSource666:pathAffine666.isEmpty?null:posed']),('puppet_mesh653.dart',['pathSource666.parts[p.index].vertices','pathAffineChecked666','pathAffine666:pose.pathAffine666']),('puppet_affine659.dart',['pathAffineChecked666','(value-expected[k]).abs()>5e-6','return geo;'])]:
   text=(ROOT/'Flutter/lib'/name).read_text()
   for token in tokens:self.assertIn(token,text)
if __name__=='__main__':unittest.main(verbosity=2)
