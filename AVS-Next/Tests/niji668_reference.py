"""Independent f32 shader arithmetic, packet shape, and source checks; not GPU execution."""
import math, random, struct, unittest
from pathlib import Path
from niji614_reference import bez
from niji616_reference import spline
from niji666_reference import f
ROOT=Path(__file__).resolve().parents[1]
def add(a,b):return tuple(f(x+y) for x,y in zip(a,b))
def sub(a,b):return tuple(f(x-y) for x,y in zip(a,b))
def mul(a,k):return tuple(f(x*k) for x in a)
def mix(a,b,t):return add(mul(a,f(1-t)),mul(b,t))
def shader(p,t,s):
 n=len(p)
 if s and n>2:
  seg=f(t*(n-1));i=min(n-2,int(seg));u=f(seg-i)
  a,b,c,d=(p[j] for j in (max(0,i-1),i,i+1,min(n-1,i+2)))
  q=sub(add(sub(mul(a,2),mul(b,5)),mul(c,4)),d);w=add(sub(add(mul(a,-1),mul(b,3)),mul(c,3)),d)
  return mul(add(add(add(mul(b,2),mul(sub(c,a),u)),mul(mul(q,u),u)),mul(mul(mul(w,u),u),u)),.5),mul(add(add(sub(c,a),mul(mul(q,2),u)),mul(mul(mul(w,3),u),u)),.5)
 p=list(p);d=[mul(sub(b,a),n-1) for a,b in zip(p,p[1:])]
 for j in range(n-1,0,-1):
  for i in range(j):
   p[i]=mix(p[i],p[i+1],t)
   if i+1<j:d[i]=mix(d[i],d[i+1],t)
 return p[0],d[0]
def reference(p,t,s):
 if s and len(p)>2:return spline(p,t),spline(p,t,True)
 return bez(p,t),bez([tuple((b-a)*(len(p)-1) for a,b in zip(x,y)) for x,y in zip(p,p[1:])],t)
def transport(p,d,a,b):
 l=math.hypot(*d);u,v=(x/l for x in d)
 return p[0]+u*a-v*b,p[1]+v*a+u*b

def valid(g,b,vertices):
 n=g[8]
 return all(math.isfinite(v) for v in g+b) and g[3]==4 and n in range(2,9) and g[9] in (0,1) and 0<=g[10]<=1 and not any(g[:3]+g[4:8]+g[11:]) and all(abs(v)<=1 for v in b[:2*n]) and not any(b[2*n:]) and all(0<=t<=1 and abs(a)<=1 and 0<=b<=1 for t,a,b in vertices)
class Tests(unittest.TestCase):
 def test_curved_stretched_transport_float32(self):
  rng=random.Random(668);accepted=0;maxerr=0
  for n in range(2,9):
   for s in (False,True):
    for _ in range(90):
     p=[(i/(n-1),rng.uniform(-.8,.8)) for i in range(n)]
     block=[tuple(map(f,v)) for v in p]
     for t in (0,1,rng.random(),rng.random(),rng.randrange(n)/(n-1)):
      a,b=rng.uniform(-1,1),rng.uniform(-1,1)
      pos,d=reference(p,t,s);q=transport(pos,d,a,b)
      tf,af,bf=f(t),f(a),f((b+1)*.5)
      pos1,d1=reference(block,tf,s)
      if math.hypot(*d1)<.05:continue
      check=transport(pos1,d1,af,2*bf-1)
      rows=[(.65,.3,.1),(-.25,1.2,-.1)]
      proj=lambda p:[x*p[0]+y*p[1]+z for x,y,z in rows]
      if max(abs(x-y) for x,y in zip(proj(q),proj(check)))>5e-6:continue
      x,d2=shader(block,tf,s);v=mul(d2,f(1/math.sqrt(f(f(d2[0]*d2[0])+f(d2[1]*d2[1])))))
      q2=add(add(x,mul(v,af)),mul((-v[1],v[0]),f(2*bf-1)))
      err=max(abs(x-y) for x,y in zip(proj(q),proj(q2)));maxerr=max(maxerr,err);self.assertLess(err,2e-5);accepted+=1
  print('admitted vertex samples:',accepted,'max clip error:',maxerr)
  self.assertGreater(accepted,6000)
 def test_degenerate_and_stretch(self):
  p=[(0.,0.)]*4
  for s in (False,True):self.assertEqual(shader(p,.5,s)[1],(0,0))
  p=[(0.,0.),(1.,0.)];q=[(0.,0.),(2.,0.)]
  self.assertNotEqual(reference(p,.25,False)[0],reference(q,.25,False)[0])
 def test_packet_and_validation(self):
  g=[0,0,0,4,0,0,0,0,8,1,.65,0,0,0,0,0];b=[v for i in range(8) for v in (i/7,0)]+[0]*128;v=[(0,-.4,.75),(1,.2,.25)]
  self.assertTrue(valid(g,b,v));self.assertFalse(valid(g,b,[(-.1,0,.5)]))
  for k,x in [(8,9),(8,2.5),(9,2),(10,2),(11,1)]:
   bad=g.copy();bad[k]=x;self.assertFalse(valid(bad,b,v))
  for k,x in [(0,float('nan')),(1,2),(16,1)]:
   bad=b.copy();bad[k]=x;self.assertFalse(valid(g,bad,v))
  raw=b'PMD8'+struct.pack('<QII',1,320,180)+bytes(24*3+12*7)+struct.pack('<16f',*g)+bytes(128+480)+struct.pack('<144f',*b)+bytes(1152)
  self.assertEqual(len(raw),20+7*12+3*(24+64+160+576))
 def test_wiring(self):
  for path,tokens in [('Flutter/lib/puppet_pose606.dart',['gpu668:(data)=>curves[child.index]=data','pathCurve668.addAll(curves)']),('Flutter/lib/puppet_mesh653.dart',['pathCurveChecked668','pathCurve668:pose.pathCurve668','return PuppetAffineGeometry659.build(xy']),('Flutter/lib/puppet_affine659.dart',['0x38444d50','original.derivative668','meta[10]=opacity','(value-expected[k]).abs()>5e-6']),('Core/avs_core/src/puppet_mesh653.rs',['magic==*b"PMD8"','invalid PMD8 curve','invalid PMD8 controls']),('Core/avs_core/src/gpu_pose_stream716.rs',['mode==4.||mode==7.||mode==11.||mode==12.{None}else{threshold}','override_opacity.unwrap_or(v[4])','grid[3]==4.||grid[3]==7.','grid[10]=threshold.unwrap_or(grid[10])']),('Core/avs_core/src/gpu_puppet653.rs',['pose_words716(pose_scratch716,vertices,grid[3],threshold)','uniform_words716(affine,grid,&lattice,&wide_lattice,large695,threshold)']),('Core/avs_core/src/gpu_puppet653.wgsl',['path_curve668(position.x)','grid_u.w==4.0','alpha=affine659.grid_01.z','2.0*opacity-1.0'])]:
   s=(ROOT/path).read_text()
   for token in tokens:self.assertIn(token,s)
if __name__=='__main__':unittest.main(verbosity=2)
