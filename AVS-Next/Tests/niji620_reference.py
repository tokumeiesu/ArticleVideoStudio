"""Independent numerical and source contract checks. Not execution of Dart."""
import math,random,unittest,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def project(x,y,z,yaw,pitch):
    cy,sy,cp,sp=math.cos(yaw),math.sin(yaw),math.cos(pitch),math.sin(pitch)
    return x*cy+z*sy,y*cp-(-x*sy+z*cy)*sp
def delta(pixel,axis,scale):
    norm=sum(x*x for x in axis)
    return sum(a*b for a,b in zip(pixel,axis))/norm if norm>1e-8 else -pixel[1]/scale
class Depth(unittest.TestCase):
    def test_projection_axis_roundtrip(self):
        rng=random.Random(620)
        for _ in range(1000):
            yaw=rng.uniform(-math.pi,math.pi);pitch=rng.uniform(-1.35,1.35);s=rng.uniform(.01,10);z=rng.uniform(-100,100);dz=rng.uniform(-100,100)
            x,y=rng.uniform(-500,500),rng.uniform(-500,500)
            a=project(x,y,z,yaw,pitch);b=project(x,y,z+dz,yaw,pitch);axis=tuple(v*s for v in project(0,0,1,yaw,pitch));p=tuple((j-i)*s for i,j in zip(a,b))
            self.assertAlmostEqual(delta(p,axis,s),dz,places=8)
    def test_front_fallback_and_perpendicular(self):
        self.assertEqual(delta((0,-20),(0,0),2),10)
        self.assertAlmostEqual(delta((4,-3),(3,4),1),0)
    def test_group_offset(self):
        start=[-2,3,10,0];selected={0,2};new=[v+(5 if i in selected else 0) for i,v in enumerate(start)]
        self.assertEqual(new,[3,3,15,0]);self.assertEqual(start,[-2,3,10,0]);self.assertEqual(new[2]-new[0],start[2]-start[0])
    def test_upstream(self):
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            b='nijigenerate-main/source/nijigenerate/viewport/depth/'
            camera=z.read(b+'camera.d').decode();tool=z.read(b+'tools/directdepth.d').decode()
        for s in ['x * cy + z * sy','y * cp - rz * sp']:self.assertIn(s,camera)
        for s in ['depthAxisView.dot(depthAxisView)','startDepths[index] + delta','projectedVerticesInRect','incActionPush(action)']:self.assertIn(s,tool)
    def test_wiring(self):
        w=(ROOT/'Flutter/lib/puppet_depth_view620.dart').read_text();d=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()
        for s in ['PuppetDepth619.read(part)','y*cols+x','depthAxis','Rect.fromPoints','onPanCancel','onPanEnd','old.revision!=widget.revision','PuppetDepthCage620.offset']:self.assertIn(s,w)
        for s in ['depthView620?depthCanvas620()','PuppetDepth619.write(doc,part.index,values)','now.snapshot[\'revision\']!=revision','armedIndex<0','PuppetDepth619.editable(doc,part.index)']:self.assertIn(s,d)
        self.assertNotIn('onCommit(',w.split('onPanUpdate:')[1].split('onPanEnd:')[0])
if __name__=='__main__':unittest.main(verbosity=2)
