"""Independent float32 Grid reference and PMD5 layout checks (not GPU execution)."""
import math, random, struct, unittest
from pathlib import Path
from niji660_reference import old, inverse
ROOT=Path(__file__).resolve().parents[1]
def f(v): return struct.unpack('<f',struct.pack('<f',v))[0]
def dot(a,x,y):return f(f(f(a[0]*x)+f(a[1]*y))+a[2])
def snap(t):return 0. if t<=f(1e-4) else 1. if t>=f(.9999) else t
def mix(a,b,t):return f(f(a*f(1-t))+f(b*t))
def coefficients(g,m,origin,ax,ay,offsets,scale):
    ox,oy=origin;dx=ax[1]-ax[0];dy=ay[1]-ay[0]
    du,dv=inverse(g,m[0],m[1],True);eu,ev=inverse(g,m[2],m[3],True)
    u,v=inverse(g,m[0]*ox+m[2]*oy+m[4],m[1]*ox+m[3]*oy+m[5])
    a=[du/dx,eu/dx,(u-ax[0])/dx,1,dv/dy,ev/dy,(v-ay[0])/dy,0]
    for x,y in zip(offsets[::2],offsets[1::2]):a.extend([(g[0]*x+g[2]*y)*scale/384,-(g[1]*x+g[3]*y)*scale/216])
    return list(map(f,a))
def gpu(a,r,x,y):
    u,v=snap(dot(a[:3],x,y)),snap(dot(a[4:7],x,y))
    return tuple(f(dot(r[k*3:k*3+3],x,y)+mix(mix(a[8+k],a[10+k],u),mix(a[12+k],a[14+k],u),v)) for k in range(2))
def grid_block(raw):
    if len(raw)!=64:raise ValueError('length')
    a=struct.unpack('<16f',raw)
    if any(not math.isfinite(v) or abs(v)>1e8 for v in a) or a[3] not in (0,1) or a[7]!=0 or any(abs(v)>4 for v in a[8:]) or (a[3]==0 and any(a)):raise ValueError('grid')
    return a
class Test(unittest.TestCase):
    def test_float32_transformed_quads(self):
        rnd=random.Random(661);n=0
        def mat():
            t=rnd.uniform(-3,3);x=rnd.uniform(.5,2)*rnd.choice([-1,1]);y=rnd.uniform(.5,2)
            return [math.cos(t)*x,math.sin(t)*x,-math.sin(t)*y,math.cos(t)*y,rnd.uniform(-5,5),rnd.uniform(-5,5)]
        for _ in range(2000):
            g,m=mat(),mat();ax=[-10,10];ay=[-8,8];offsets=[rnd.uniform(-3,3) for _ in range(8)];scale=5
            xy=[(rnd.uniform(-20,20),rnd.uniform(-20,20)) for _ in range(8)];ox,oy=xy[0];a=coefficients(g,m,(ox,oy),ax,ay,offsets,scale)
            r=list(map(f,[m[0]*scale/384,m[2]*scale/384,(m[0]*ox+m[2]*oy+m[4])*scale/384,-m[1]*scale/216,-m[3]*scale/216,-(m[1]*ox+m[3]*oy+m[5])*scale/216]))
            expected=old(ax,ay,g,m,xy,xy,offsets)
            for (x,y),(ex,ey) in zip(xy,expected):
                x,y=f(x-ox),f(y-oy)
                if any(sum(abs(a[k+j])*abs(z) for j,z in enumerate([x,y,1]))>8 or min(abs(dot(a[k:k+3],x,y)-1e-4),abs(dot(a[k:k+3],x,y)-.9999))<4e-6 for k in [0,4]):continue
                p=gpu(a,r,x,y);q=((m[0]*ex+m[2]*ey+m[4])*scale/384,-(m[1]*ex+m[3]*ey+m[5])*scale/216)
                self.assertLess(max(abs(p[i]-q[i]) for i in range(2)),1e-5);n+=1
        self.assertGreater(n,14000)
    def test_snap_and_corner_order(self):
        a=[1,0,0,1,0,1,0,0,0,0,1,0,0,1,1,1];r=[0]*6
        for x,y in [(-2,-1),(1,1),(.0001,.9999),(.25,.75),(2,.2)]:
            p=gpu(a,r,x,y);self.assertAlmostEqual(p[0],snap(f(x)),places=6);self.assertAlmostEqual(p[1],snap(f(y)),places=6)
    def test_packet_block(self):
        a=[1,0,0,1,0,1,0,0,0,0,1,0,0,1,1,1];raw=struct.pack('<16f',*a);self.assertEqual(grid_block(raw),tuple(a));self.assertEqual(grid_block(bytes(64)),(0,)*16)
        for i in range(64):self.assertRaises(ValueError,grid_block,raw[:i])
        for i,v in [(3,2),(7,1),(8,5),(0,float('nan')),(3,0)]:
            b=a.copy();b[i]=v;self.assertRaises(ValueError,grid_block,struct.pack('<16f',*b))
    def test_wiring(self):
        for file,terms in [('Flutter/lib/puppet_pose606.dart',['directGridOffsets661[grid.index]','gridSource661:directGridOffsets661.isEmpty?null:posed']),('Flutter/lib/puppet_frame647.dart',['_plan664.resolve(pose,source.doc)']),('Flutter/lib/puppet_mesh653.dart',['gridSource661:pose.gridSource661','directGridOffsets661:pose.directGridOffsets661','gridQuad661','if(sample[i]!=base[i])return false','if(sample.length!=base.length)return false','buildBlend655']),('Flutter/lib/puppet_affine659.dart',['0x35444d50','value-ex','grids.length*64']),('Core/avs_core/src/puppet_mesh653.rs',['PMD5 grid precision bound','grids.next().unwrap_or([0.;16])']),('Core/avs_core/src/gpu_pose_stream716.rs',['chain(grid.iter())']),('Core/avs_core/src/gpu_puppet653.rs',['uniform_words716(affine,grid,&lattice,&wide_lattice,large695,threshold)','p.grid661','m.grid661']),('Core/avs_core/src/gpu_puppet653.wgsl',['snap_grid661','mix(mix(affine659.grid_01.xy','clip+='])]:
            s=(ROOT/file).read_text()
            for term in terms:self.assertIn(term,s)
if __name__=='__main__':unittest.main(verbosity=2)
