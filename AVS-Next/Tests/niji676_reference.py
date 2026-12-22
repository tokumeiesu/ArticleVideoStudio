"""Independent support frame/OSC reference and wiring checks, not Dart execution."""
import math,struct,random,unittest,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
FILES=Path('/mnt/data')
def oscstr(s):
    b=s.encode()+b'\0';return b+b'\0'*((-len(b))%4)
def message(path,tags,name,values):return oscstr(path)+oscstr(tags)+oscstr(name)+struct.pack('>'+len(values)*'f',*values)
def rot(q):
    qx,qy,qz,qw=q;n=math.sqrt(sum(v*v for v in q));w,x,y,z=qw/n,-qz/n,qx/n,-qy/n
    return tuple(map(math.degrees,(math.atan2(2*(w*x+y*z),1-2*(x*x+y*y)),math.asin(max(-1,min(1,2*(w*y-z*x)))),math.atan2(2*(w*z+x*y),1-2*(y*y+z*z)))))
class Test(unittest.TestCase):
    def test_support_frame(self):
        rng=random.Random(676)
        for nx,ny in ((0,1),(0,-1),(1,0),(-1,0)):
            for _ in range(1000):
                x,y=rng.uniform(-100,100),rng.uniform(-100,100)
                n=x*nx+y*ny;t=x*ny-y*nx
                self.assertAlmostEqual(n*nx+t*ny,x);self.assertAlmostEqual(n*ny-t*nx,y)
                u,v=rng.random(),rng.random();dx=u*ny-v*nx;dy=-u*nx-v*ny
                self.assertAlmostEqual(dx*nx+dy*ny,-v);self.assertAlmostEqual(dx*ny-dy*nx,u)
    def test_quaternion(self):
        for index,axis,sign in [(0,1,1),(1,2,-1),(2,0,-1)]:
            for degree in [-60,-15,0,15,60]:
                q=[0.,0.,0.,math.cos(math.radians(degree/2))];q[index]=math.sin(math.radians(degree/2))
                angle=rot(q);self.assertAlmostEqual(angle[axis],degree*sign)
                self.assertAlmostEqual(sum(abs(a) for i,a in enumerate(angle) if i!=axis),0)
    def test_osc_wire(self):
        a=message('/VMC/Ext/Blend/Val',',sf','EyeBlink',[.25]);b=message('/VMC/Ext/Bone/Pos',',sfffffff','Head',[1,2,3,0,0,0,1]);pack=oscstr('#bundle')+struct.pack('>Q',1)+struct.pack('>I',len(a))+a+struct.pack('>I',len(b))+b
        self.assertEqual(len(pack)%4,0);self.assertEqual(struct.unpack_from('>I',pack,16)[0],len(a));self.assertEqual(struct.unpack('>f',a[-4:])[0],.25);self.assertEqual(struct.unpack('>7f',b[-28:]),(1,2,3,0,0,0,1))
    def test_wiring(self):
        for f,words in {'puppet_auto_physics671.dart':['directions','createMany','indexWhere','settings.$1*x*ny','top*nx+t*ny','PuppetDocument.parse(next.encode())'],'puppet_docks.dart':['autoPhysics676','Material Review','PuppetAutoPhysics671.createMany','current.snapshot[\'revision\']!=rev'],'niji_vmc676.dart':['/VMC/Ext/Blend/Val','/VMC/Ext/Bone/Pos','depth>4','norm<1e-8','getFloat32'],'niji_live607.dart':['InternetAddress.loopbackIPv4','reusePort:false','NijiVmc676.decode','accepted.contains(e.key)','<=500','session.evaluate({...signals,...trackingSignals696},dt,events:_eventKeys,time:now/1000000)','stopVmc(notify:false)']}.items():
            s=(ROOT/'Flutter/lib'/f).read_text()
            for w in words:self.assertIn(w,s)
    def test_upstream(self):
        with zipfile.ZipFile(FILES/'nijigenerate-main.zip') as z:
            p=z.read('nijigenerate-main/source/nijigenerate/autorig/deterministic/physics.d').decode();self.assertIn('RigPhysicsFrame(fixed,[v[1],-v[0]],v,length)',p);self.assertIn('ngRigPhysicsDisplacement',p)
        with zipfile.ZipFile(FILES/'nijiexpose-main.zip') as z:
            p=z.read('nijiexpose-main/native/src/tracking/ext/exvmc.cpp').decode();q=z.read('nijiexpose-main/native/port/ft/adaptor.hpp').decode();h=z.read('nijiexpose-main/native/src/tracking/ext/exvmc.hpp').decode()
            self.assertIn('msg.arg<float>(7),-msg.arg<float>(6),msg.arg<float>(4),-msg.arg<float>(5)',p);self.assertIn('port=39540',h);self.assertIn('std::asin(2.0*(w*y-z*x))',q)
if __name__=='__main__':unittest.main(verbosity=2)
