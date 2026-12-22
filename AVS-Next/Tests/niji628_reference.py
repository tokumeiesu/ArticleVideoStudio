"""Independent CPU quaternion/matrix reference, plus source wiring checks. Not Dart execution."""
import math,random,unittest,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
CODE=(ROOT/'Flutter/lib/puppet_skin628.dart').read_text()
UI=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()

def dot(a,b):return sum(x*y for x,y in zip(a,b))
def add(a,b):return tuple(x+y for x,y in zip(a,b))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def mul(a,s):return tuple(x*s for x in a)
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def unit(a):return mul(a,1/math.sqrt(dot(a,a)))
def qaxis(a,t):return (math.cos(t/2),*mul(unit(a),math.sin(t/2)))
def qmul(a,b):
    w,*v=a;s,*u=b
    return (w*s-dot(v,u),*add(add(mul(v,s),mul(u,w)),cross(v,u)))
def inverse(q):return (q[0],*mul(q[1:],-1))
def apply(q,v):
    t=mul(cross(q[1:],v),2)
    return add(add(v,mul(t,q[0])),cross(q[1:],t))
def rest(d,roll):
    u=(0,1,0);d=unit(d);c=dot(u,d)
    q=qaxis((1,0,0),math.pi) if c< -1+1e-12 else unit((1+c,*cross(u,d)))
    return unit(qmul(q,qaxis(u,roll)))
def euler(x,y,z):return unit(qmul(qmul(qaxis((0,0,1),z),qaxis((0,1,0),-y)),qaxis((1,0,0),-x)))
def matrix_euler(v,x,y,z):
    a,b,c=v;cx,sx=math.cos(x),-math.sin(x);cy,sy=math.cos(y),-math.sin(y);cz,sz=math.cos(z),math.sin(z)
    b,c=b*cx-c*sx,b*sx+c*cx;a,c=a*cy+c*sy,-a*sy+c*cy
    return (a*cz-b*sz,a*sz+b*cz,c)
class Tests(unittest.TestCase):
    def near(self,a,b):
        for x,y in zip(a,b):self.assertAlmostEqual(x,y,places=8)
    def test_euler(self):
        rng=random.Random(628)
        for _ in range(1000):
            xyz=[rng.uniform(-math.pi,math.pi) for _ in range(3)];v=[rng.uniform(-100,100) for _ in range(3)]
            self.near(apply(euler(*xyz),v),matrix_euler(v,*xyz))
            self.near(apply(inverse(euler(*xyz)),apply(euler(*xyz),v)),v)
    def test_rest_alignment(self):
        rng=random.Random(629)
        for d in [(0,-1,0),(0,1,0),(0,0,1)]+[tuple(rng.uniform(-1,1) for _ in range(3)) for _ in range(500)]:
            q=rest(d,.7);self.near(apply(q,(0,1,0)),unit(d));self.near(apply(q,apply(inverse(q),d)),d)
    def test_fk_parent(self):
        p=(1,2,3);h=(1,12,8);v=(4,15,9);rp=rest((0,10,5),.2);rc=rest((3,1,5),.7);q=euler(.5,.7,.3);world=qmul(rp,q);tr=(2,3,4)
        ph=add(p,tr);ch=add(ph,apply(world,apply(inverse(rp),sub(h,p))));cw=qmul(qmul(world,inverse(rp)),rc)
        self.near(add(ch,apply(cw,apply(inverse(rc),sub(v,h)))),add(ph,apply(world,apply(inverse(rp),sub(v,p)))))
        self.near(apply(euler(0,math.pi/2,0),(0,0,10)),(-10,0,0))
    def test_reference_and_connections(self):
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            up=z.read('nijigenerate-main/source/nijigenerate/commands/depth/bone.d').decode()
        for x in ['rb.worldQuaternion = rb.worldPosePrefix * rb.poseQuaternion','rb.skinMatrix = composeMatrix(rb.worldHead, rb.worldQuaternion) * rb.inverseBindMatrix','quat.eulerRotation(-pitch, -yaw, roll)']:self.assertIn(x,up)
        for x in ['p.world*p.rest.inverse*rest*rot','rest.inverse.apply(p-head)',"b.raw['lockTranslation']==true",'PuppetSkin627.weights','transform(v)-v','Source Rotationの専用補正は未対応','!replace','key.write(d,target,offsets']:
            self.assertIn(x,CODE)
        for x in ['PuppetSkin628.write','PuppetSkin627.write','Spatial FK (XYZ)','Move Z','Pitch X','poses.clear()','now.snapshot[\'revision\']!=revision']:
            self.assertIn(x,UI)
if __name__=='__main__':unittest.main(verbosity=2)
