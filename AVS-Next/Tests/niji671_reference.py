"""Independent numerical checks and source wiring; not a Dart or GPU execution."""
import math,random,unittest,zipfile,sys,json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
UPSTREAM=sys.argv.pop(1) if len(sys.argv)>1 and sys.argv[1].endswith('.zip') else None

def smooth(v):
    t=max(0,min(1,v));return t*t*(3-2*t)
def weight(t,two):
    if two:
        s=smooth((t-.16)/.68);return 16*s*s*(1-s)*(1-s)
    return smooth((t-.16)/.84)
def add(a,b):return (a[0]+b[0],a[1]+b[1])
def sub(a,b):return (a[0]-b[0],a[1]-b[1])
def mul(a,b):return (a[0]*b,a[1]*b)
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def transport(rest,dest,p):
    ab=sub(rest[1],rest[0]);v=sub(dest[1],dest[0]);n=math.hypot(*ab);m=math.hypot(*v);u=mul(ab,1/n);w=mul(v,1/m)
    t=max(0,min(1,dot(sub(p,rest[0]),ab)/(n*n)));a=add(rest[0],mul(ab,t));b=add(dest[0],mul(v,t));r=sub(p,a)
    return add(add(b,mul(w,dot(r,u))),mul((-w[1],w[0]),dot(r,(-u[1],u[0]))))
def area(a,b,c):
    ab=sub(b,a);ac=sub(c,a);return ab[0]*ac[1]-ab[1]*ac[0]
class Test(unittest.TestCase):
 def test_chain_translations(self):
    rng=random.Random(671)
    for _ in range(1000):
      parent=[(-10.,0.),(10.,0.)];child=[(-3.,-2.),(4.,5.)];leaf=(rng.uniform(-20,20),rng.uniform(-20,20));a=(rng.uniform(-10,10),rng.uniform(-10,10));b=(rng.uniform(-10,10),rng.uniform(-10,10))
      parent2=[add(p,a) for p in parent];child2=[transport(parent,parent2,add(p,b)) for p in child];actual=transport(child,child2,leaf)
      self.assertLess(math.dist(actual,add(add(leaf,a),b)),1e-10)
 def test_nested_bend_transport(self):
    parent=[(-2.,0.),(2.,0.)];dest=[(-2.,0.),(2.,4.)];child=[(-1.,0.),(1.,0.)];c=[transport(parent,dest,p) for p in child]
    self.assertNotEqual(c,child);self.assertLess(math.dist(transport(child,c,child[0]),c[0]),1e-10)
    self.assertLess(math.dist(transport(child,c,child[1]),c[1]),1e-10)
 def test_anchor_weights(self):
    self.assertEqual(weight(0,False),0);self.assertEqual(weight(.16,False),0);self.assertEqual(weight(1,False),1)
    self.assertEqual(weight(0,True),0);self.assertAlmostEqual(weight(1,True),0);self.assertAlmostEqual(weight(.5,True),1)
    for i in range(101): self.assertTrue(0<=weight(i/100,False)<=1 and 0<=weight(i/100,True)<=1+1e-12)
 def test_triangle_safety_for_interpolation(self):
    rng=random.Random(1671)
    for _ in range(1000):
      p=[(0.,0.),(1.,0.),(0.,1.)];w=[rng.random() for i in range(3)];dx,dy=rng.uniform(-2,2),rng.uniform(-2,2)
      def ratio(x,y,g):return area(*[add(v,(g*q*x*dx,g*q*y*dy)) for v,q in zip(p,w)])/area(*p)
      gain=1.
      while min(ratio(x,y,gain) for x in [-1,1] for y in [-1,1])<.05:gain*=.5
      for i in range(10):self.assertGreaterEqual(ratio(rng.uniform(-1,1),rng.uniform(-1,1),gain),.05-1e-12)
 def test_wiring(self):
    for file,tokens in {
      'puppet_docks.dart':['niji-empty-left-tools','niji-empty-right-options','niji-floating-inspector','parameterFraction671','PuppetAutoPhysics671.create','doc.wrapOuterPath671','display.pathOffsets671'],
      'puppet_path_nested671.dart':['spec.transport671','spec.apply','gpu668:(data)=>curves[child.index]=data','return (leaves,cages,curves)'],
      'puppet_pose606.dart':['PuppetPathNested671.evaluate','pathOffsets671.addAll(cages)','pathCurve668.addAll(curves)','nestedPaths671.contains(path.index)'],
      'puppet_auto_physics671.dart':['PuppetPhysics637.create','spring:true','pinned.addAll','List.generate(3,(_)=>List.filled(3,true))','while(gain>=1/128'],
      'puppet_keys609.dart':['PuppetPathNested671.scope(doc,part)'],
      'puppet_document.dart':['wrapOuterPath671','_nextResourceUuid608()'],
      }.items():
        s=(ROOT/'Flutter/lib'/file).read_text()
        for token in tokens:self.assertIn(token,s)
 def test_upstream(self):
    if not UPSTREAM:self.skipTest('provide source archive')
    with zipfile.ZipFile(UPSTREAM) as z:
      def read(s):return z.read('nijigenerate-main/'+s).decode()
      policy=json.loads(read('res/autorig/physics-policy.json'));self.assertEqual(policy['anchor_band_fraction'],.16);self.assertEqual(policy['profiles']['hair']['amplitude_ratio'],[.32,.21]);self.assertEqual(policy['settings']['angle_damping'],.2)
      for name,need in [('source/nijigenerate/widgets/output.d',['class ViewOutput','igBegin(popupName']),('source/nijigenerate/autorig/deterministic/physics.d',['ngRigPhysicsWeights','ngRigPhysicsProtectTriangles','ngRigPhysicsNoInversion']),('source/nijigenerate/panels/viewport.d',['ToolArea','OptionsArea','##ViewportControls'])]:
        s=read(name)
        for t in need:self.assertIn(t,s)
if __name__=='__main__':unittest.main(verbosity=2)
