"""Independent float32 lattice reference, not execution of Dart/Rust/WGSL."""
import random, math, struct, unittest
from pathlib import Path
from niji660_reference import old
from niji661_reference import f, dot, snap, mix, coefficients
ROOT=Path(__file__).resolve().parents[1]
def block(ax,ay,offsets,g,scale):
    b=[0.]*40
    for start,a in [(0,ax),(4,ay)]:
        for i,x in enumerate(a):b[start+i]=f((x-a[0])/(a[-1]-a[0]))
    for i in range(0,len(offsets),2):
        x,y=offsets[i:i+2];b[8+i]=f((g[0]*x+g[2]*y)*scale/384);b[9+i]=f(-(g[1]*x+g[3]*y)*scale/216)
    return b
def cell(a,t):
    t=max(0.,min(1.,t));i=0
    for j in range(1,len(a)-1):
        if t>=a[j]:i=j
    v=f(f(t-a[i])/f(a[i+1]-a[i]));return i,snap(v),v
def shader(a,b,r,x,y,nx,ny):
    ix,u,tu=cell(b[:nx],dot(a[:3],x,y));iy,v,tv=cell(b[4:4+ny],dot(a[4:7],x,y))
    j=8+2*(iy*nx+ix)
    return tuple(f(dot(r[k*3:k*3+3],x,y)+mix(mix(b[j+k],b[j+2+k],u),mix(b[j+2*nx+k],b[j+2*nx+2+k],u),v)) for k in range(2)),tu,tv
def validate(g,b):
    if len(b)!=40 or any(not math.isfinite(x) or abs(x)>4 for x in b):return False
    if g[3]!=2:return not any(b)
    nx,ny=g[8:10]
    if nx not in (2,3,4) or ny not in (2,3,4) or any(g[10:]):return False
    for start,n in [(0,nx),(4,ny)]:
        a=b[start:start+n]
        if a[0]!=0 or a[-1]!=1 or any(y-x<.05 for x,y in zip(a,a[1:])) or any(b[start+n:start+4]):return False
    return not any(b[8+2*nx*ny:])
class Test(unittest.TestCase):
    def test_random_nonuniform_lattices(self):
        rng=random.Random(662);accepted=0
        def matrix():
            t=rng.uniform(-3,3);x=rng.uniform(.7,1.5)*rng.choice([-1,1]);y=rng.uniform(.7,1.5)
            return [math.cos(t)*x,math.sin(t)*x,-math.sin(t)*y,math.cos(t)*y,rng.uniform(-3,3),rng.uniform(-3,3)]
        for _ in range(2000):
            nx,ny=rng.choice([(2,3),(3,2),(3,3),(4,2),(2,4),(4,3),(3,4),(4,4)])
            def axis(n):return [-10]+sorted(rng.sample(range(-8,9,2),n-2))+[10]
            ax,ay=axis(nx),axis(ny);g,m=matrix(),matrix();off=[rng.uniform(-2,2) for _ in range(2*nx*ny)];scale=4
            xy=[(rng.uniform(-12,12),rng.uniform(-12,12)) for _ in range(8)];ox,oy=xy[0]
            a=coefficients(g,m,(ox,oy),[ax[0],ax[-1]],[ay[0],ay[-1]],[0]*8,scale);a[3]=2;a[8:10]=[nx,ny]
            b=block(ax,ay,off,g,scale);self.assertTrue(validate(a,b));r=list(map(f,[m[0]*scale/384,m[2]*scale/384,(m[0]*ox+m[2]*oy+m[4])*scale/384,-m[1]*scale/216,-m[3]*scale/216,-(m[1]*ox+m[3]*oy+m[5])*scale/216]))
            for (x,y),(ex,ey) in zip(xy,old(ax,ay,g,m,xy,xy,off)):
                x,y=f(x-ox),f(y-oy)
                if any(sum(abs(a[k+j])*abs(z) for j,z in enumerate([x,y,1]))>2 for k in [0,4]):continue
                p,tu,tv=shader(a,b,r,x,y,nx,ny)
                if any(min(abs(t-.0001),abs(t-.9999))<3e-5 for t in (tu,tv)):continue
                q=((m[0]*ex+m[2]*ey+m[4])*scale/384,-(m[1]*ex+m[3]*ey+m[5])*scale/216)
                self.assertLess(max(abs(p[i]-q[i]) for i in range(2)),1e-5);accepted+=1
        self.assertGreater(accepted,8000)
    def test_boundaries(self):
        a=[0,.25,.75,1]
        for t,e in [(-1,(0,0)),(0,(0,0)),(.25,(1,0)),(.5,(1,.5)),(.75,(2,0)),(1,(2,1)),(2,(2,1))]:self.assertEqual(cell(a,t)[:2],e)
    def test_wire_validation(self):
        g=[1,0,0,2,0,1,0,0,3,4]+[0]*6;b=[0,.25,1,0,0,.25,.75,1]+[.1]*24+[0]*8
        self.assertTrue(validate(g,b));self.assertTrue(validate([0]*16,[0]*40));self.assertEqual(len(struct.pack('<40f',*b)),160)
        for i,v in [(1,0),(2,.9),(3,.1),(6,.251),(8,float('nan')),(39,1)]:
            c=b.copy();c[i]=v;self.assertFalse(validate(g,c))
        for i,v in [(8,3.5),(9,5),(10,1)]:
            c=g.copy();c[i]=v;self.assertFalse(validate(c,b))
    def test_wiring(self):
        for file,terms in [('Flutter/lib/puppet_pose606.dart',['spec.x.length<=17&&spec.y.length<=17']),('Flutter/lib/puppet_mesh653.dart',['gridLattice662','gridQuad661']),('Flutter/lib/puppet_affine659.dart',['0x36444d50','lattices.length*160','value-ex']),('Core/avs_core/src/puppet_mesh653.rs',['PMD6','validate_lattice662','lattice662:[f32;40]']),('Core/avs_core/src/gpu_pose_stream716.rs',['chain(lattice.iter())']),('Core/avs_core/src/gpu_puppet653.rs',['uniform_words716(affine,grid,&lattice,&wide_lattice,large695,threshold)','p.lattice662','m.lattice662']),('Core/avs_core/src/gpu_puppet653.wgsl',['lattice_cell662','lattice_point662','grid_u.w==2.0'])]:
            s=(ROOT/file).read_text()
            for t in terms:self.assertIn(t,s)
if __name__=='__main__':unittest.main(verbosity=2)
