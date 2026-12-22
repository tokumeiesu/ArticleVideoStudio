"""Independent wide-lattice float32 reference and PMD7 layout; no GPU execution."""
import math, random, struct, unittest
from pathlib import Path
from niji660_reference import old
from niji661_reference import f, dot, snap, mix, coefficients
from niji662_reference import cell
ROOT=Path(__file__).resolve().parents[1]
def wide_block(ax,ay,off,g,scale):
    b=[0.]*144
    for start,a in [(0,ax),(8,ay)]:
        for i,x in enumerate(a): b[start+i]=f((x-a[0])/(a[-1]-a[0]))
    for i in range(0,len(off),2):
        x,y=off[i:i+2];b[16+i]=f((g[0]*x+g[2]*y)*scale/384);b[17+i]=f(-(g[1]*x+g[3]*y)*scale/216)
    return b
def search(a,p):
    t=max(0.,min(1.,p));lo,hi=0,len(a)-1;steps=0
    while hi-lo>1:
        mid=(lo+hi)//2
        if t<a[mid]:hi=mid
        else:lo=mid
        steps+=1
    v=f(f(t-a[lo])/f(a[hi]-a[lo]));return lo,snap(v),v,steps
def shader(a,b,r,x,y,nx,ny):
    ix,u,tu,_=search(b[:nx],dot(a[:3],x,y));iy,v,tv,_=search(b[8:8+ny],dot(a[4:7],x,y));j=16+2*(iy*nx+ix)
    return tuple(f(dot(r[k*3:k*3+3],x,y)+mix(mix(b[j+k],b[j+2+k],u),mix(b[j+2*nx+k],b[j+2*nx+2+k],u),v)) for k in range(2)),tu,tv
def validate(g,b):
    if len(b)!=144 or any(not math.isfinite(x) or abs(x)>4 for x in b):return False
    if g[3]!=3:return not any(b)
    nx,ny=g[8:10]
    if nx not in range(2,9) or ny not in range(2,9) or max(nx,ny)<=4 or any(g[10:]):return False
    for start,n in [(0,nx),(8,ny)]:
        a=b[start:start+n]
        if a[0]!=0 or a[-1]!=1 or any(y-x<.05 for x,y in zip(a,a[1:])) or any(b[start+n:start+8]):return False
    return not any(b[16+2*nx*ny:])
class Test(unittest.TestCase):
    def test_wide_random(self):
        rng=random.Random(663);accepted=0;shapes=set()
        def matrix():
            t=rng.uniform(-3,3);x=rng.uniform(.7,1.5)*rng.choice([-1,1]);y=rng.uniform(.7,1.5)
            return [math.cos(t)*x,math.sin(t)*x,-math.sin(t)*y,math.cos(t)*y,rng.uniform(-3,3),rng.uniform(-3,3)]
        for _ in range(2000):
            nx,ny=rng.choice([(x,y) for x in range(2,9) for y in range(2,9) if max(x,y)>4]);shapes.add((nx,ny))
            def axis(n):return [-10]+sorted(rng.sample(range(-8,9,2),n-2))+[10]
            ax,ay=axis(nx),axis(ny);g,m=matrix(),matrix();off=[rng.uniform(-2,2) for _ in range(2*nx*ny)];scale=4
            xy=[(rng.uniform(-12,12),rng.uniform(-12,12)) for _ in range(8)];ox,oy=xy[0]
            a=coefficients(g,m,(ox,oy),[ax[0],ax[-1]],[ay[0],ay[-1]],[0]*8,scale);a[3]=3;a[8:10]=[nx,ny]
            b=wide_block(ax,ay,off,g,scale);self.assertTrue(validate(a,b));r=list(map(f,[m[0]*scale/384,m[2]*scale/384,(m[0]*ox+m[2]*oy+m[4])*scale/384,-m[1]*scale/216,-m[3]*scale/216,-(m[1]*ox+m[3]*oy+m[5])*scale/216]))
            for (x,y),(ex,ey) in zip(xy,old(ax,ay,g,m,xy,xy,off)):
                x,y=f(x-ox),f(y-oy)
                if any(sum(abs(a[k+j])*abs(z) for j,z in enumerate([x,y,1]))>2 for k in [0,4]):continue
                p,tu,tv=shader(a,b,r,x,y,nx,ny)
                if any(min(abs(t-.0001),abs(t-.9999))<3e-5 for t in (tu,tv)):continue
                q=((m[0]*ex+m[2]*ey+m[4])*scale/384,-(m[1]*ex+m[3]*ey+m[5])*scale/216)
                self.assertLess(max(abs(p[i]-q[i]) for i in range(2)),1e-5);accepted+=1
        self.assertEqual(len(shapes),40);self.assertGreater(accepted,8000)
    def test_binary_search_matches_linear(self):
        rng=random.Random(7)
        for n in range(2,9):
            a=[0]+sorted(rng.sample(range(1,16),n-2))+[16];a=[f(x/16) for x in a]
            for p in [-1,2,*a,*[rng.uniform(-.1,1.1) for _ in range(1000)]]:
                actual=search(a,p);self.assertEqual(actual[:3],cell(a,p));self.assertLessEqual(actual[3],3)
    def test_wire_validation_and_layout(self):
        g=[1,0,0,3,0,1,0,0,5,8]+[0]*6;b=wide_block([0,1,2,3,4],list(range(8)),[.1]*80,[1,0,0,1,0,0],1)
        self.assertTrue(validate(g,b));self.assertTrue(validate([0]*16,[0]*144));self.assertEqual(len(struct.pack('<144f',*b)),576)
        for i,v in [(1,0),(4,.9),(5,.1),(10,.143),(16,float('nan')),(143,1)]:
            c=b.copy();c[i]=v;self.assertFalse(validate(g,c))
        for i,v in [(8,5.5),(9,9),(10,1)]:
            c=g.copy();c[i]=v;self.assertFalse(validate(c,b))
        # 3 draws: mixed legacy grid and wide grid. Old block is retained.
        body=bytes(3*24+12*7);raw=b'PMD7'+struct.pack('<QII',1,320,180)+body+bytes(3*64+3*160)+struct.pack('<144f',*b)+bytes(2*576)
        self.assertEqual(len(raw),20+7*12+3*(24+64+160+576));self.assertEqual(struct.unpack_from('<144f',raw,20+len(body)+3*224),tuple(b))
    def test_wiring(self):
        for file,terms in [('Flutter/lib/puppet_pose606.dart',['spec.x.length<=17&&spec.y.length<=17']),('Flutter/lib/puppet_mesh653.dart',['gridLattice662']),('Flutter/lib/puppet_affine659.dart',['0x37444d50','wideLattices.length*576','offsetBase+2*(iy*nx+ix)']),('Core/avs_core/src/puppet_mesh653.rs',['PMD7','validate_lattice663','lattice663:[f32;144]','size_of::<Mask>()']),('Core/avs_core/src/gpu_pose_stream716.rs',['chain(wide.iter())']),('Core/avs_core/src/gpu_puppet653.rs',['uniform_words716(affine,grid,&lattice,&wide_lattice,large695,threshold)','p.lattice663','m.lattice663']),('Core/avs_core/src/gpu_puppet653.wgsl',['lattice_cell663','wide_lattice:array<vec4<f32>,36>','grid_u.w==3.0'])]:
            s=(ROOT/file).read_text()
            for t in terms:self.assertIn(t,s)
if __name__=='__main__':unittest.main(verbosity=2)
