"""Independent numeric/source checks; Dart runtime is not exercised."""
import math,unittest,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def rnd(x):return math.copysign(math.floor(abs(x)*1000+.5)/1000,x)
def ring(points,depths,a,b,amount,width,hardness):
    h=abs(b[0]-a[0])>=abs(b[1]-a[1]);i=0 if h else 1;j=1-i
    mid=(a[j]+b[j])/2;span=b[i]-a[i];out=list(depths)
    for k,p in enumerate(points):
        t=(p[i]-a[i])/span
        if 0<=t<=1:
            v=amount*math.sin(math.pi*(1-t))*math.exp(-(abs(p[j]-mid)/width)**hardness*2.2)
            if abs(v)>1e-6:out[k]=rnd(out[k]+v)
    return out
def plane(points,depths,center,rx,ry,angle,target,strength):
    a=-math.radians(angle);c,s=math.cos(a),math.sin(a)
    norms=[math.hypot((c*(x-center[0])-s*(y-center[1]))/rx,(s*(x-center[0])+c*(y-center[1]))/ry) for x,y in points]
    inside=[d for d,n in zip(depths,norms) if n<=1];around=[d for d,n in zip(depths,norms) if 1<n<=1.35]
    if not inside or strength==0:return list(depths)
    v=target or sum(around or inside)/len(around or inside)
    return [rnd(d+(v-d)*strength*(.45+.55*(1-n))) if n<=1 else d for d,n in zip(depths,norms)]
class Tests(unittest.TestCase):
    def test_ring_center_endpoints_and_falloff(self):
        p=[(0,0),(5,0),(10,0),(5,2),(11,0)];self.assertEqual(ring(p,[0]*5,(0,0),(10,0),1,2,2),[0,1,0,.111,0]);self.assertEqual(ring(p,[0]*5,(10,0),(0,0),-1,2,2),[0,-1,0,-.111,0])
    def test_vertical_ring(self):
        p=[(0,0),(0,5),(0,10),(2,5)];self.assertEqual(ring(p,[0]*4,(0,0),(0,10),2,2,2),[0,2,0,.222])
    def test_plane_target_and_boundary(self):
        self.assertEqual(plane([(0,0),(10,0),(12,0),(20,0)],[0,0,1,5],(0,0),10,10,0,0,1),[1,.45,1,5])
        self.assertEqual(plane([(0,0),(10,0)],[0,2],(0,0),10,10,0,-1,1),[-1,.65])
    def test_plane_rotation_and_noop(self):
        p=[(0,0),(0,8),(8,0)];self.assertEqual(plane(p,[0]*3,(0,0),10,2,90,1,1),[1,.56,0]);self.assertEqual(plane(p,[.1234,0,0],(0,0),10,2,90,1,0),[.1234,0,0])
    def test_upstream_and_wiring(self):
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            prefix='nijigenerate-main/source/nijigenerate/viewport/depth/'
            op=z.read(prefix+'tools/operation.d').decode();target=z.read(prefix+'common/targetview.d').decode()
        for token in ['op.amount * sin(angle)','nearest.z * falloff','ringSum / cast(float)ringCount','0.45f + centerWeight * 0.55f']:self.assertIn(token,op)
        for token in ['DepthTargetDisplayPlaneSize = 2.9f','DepthTargetDisplayZScale = 0.42f']:self.assertIn(token,target)
        w=(ROOT/'Flutter/lib/puppet_depth_view620.dart').read_text();d=(ROOT/'Flutter/lib/puppet_docks.dart').read_text();t=(ROOT/'Flutter/lib/puppet_depth_tools621.dart').read_text()
        for token in ['PuppetDepthTools621.ring','PuppetDepthTools621.plane','widget.revision!=revision','commit(result)','-z*depthUnit','showDialog<List<double>>']:self.assertIn(token,w)
        self.assertIn('PuppetDepth619.write(doc,part.index,values)',d);self.assertIn('(.42/2.9)',t)
if __name__=='__main__':unittest.main(verbosity=2)
