"""Independent PMDD float32 and packet-layout regression (not GPU execution)."""
import math,random,struct,unittest
from pathlib import Path
from niji660_reference import old
from niji661_reference import f,dot,mix,coefficients
from niji663_reference import search
from niji694_reference import gather
ROOT=Path(__file__).resolve().parents[1]
class Test(unittest.TestCase):
    def test_large_grid(self):
        rng=random.Random(695);n=0;worst=0.;shapes=set()
        for nx in range(2,18):
            for ny in range(2,18):
                if max(nx,ny)<=8:continue
                shapes.add((nx,ny))
                for _ in range(8):
                    def axis(k):
                        weights=[rng.uniform(.8,1.2) for i in range(k-1)];total=sum(weights);a=[-10.]
                        for w in weights:a.append(a[-1]+20*w/total)
                        a[-1]=10.;return a
                    ax,ay=axis(nx),axis(ny)
                    def mat():
                        t=rng.uniform(-2,2);sx=rng.uniform(.8,1.2)*rng.choice([-1,1]);sy=rng.uniform(.8,1.2)
                        return [math.cos(t)*sx,math.sin(t)*sx,-math.sin(t)*sy,math.cos(t)*sy,rng.uniform(-1,1),rng.uniform(-1,1)]
                    g,m=mat(),mat();off=[rng.uniform(-1,1) for i in range(nx*ny*2)];scale=4;xy=[(rng.uniform(-9,9),rng.uniform(-9,9)) for i in range(8)];ox,oy=xy[0]
                    a=coefficients(g,m,(ox,oy),[ax[0],ax[-1]],[ay[0],ay[-1]],[0]*8,scale);a[3]=9;a[8:10]=[nx,ny]
                    b=[0.]*640
                    for start,axis0 in [(0,ax),(20,ay)]:
                        for i,x in enumerate(axis0):b[start+i]=f((x-axis0[0])/(axis0[-1]-axis0[0]))
                        self.assertTrue(all(b[start+i+1]-b[start+i]>=.025 for i in range(len(axis0)-1)))
                    for i in range(0,len(off),2):
                        x,y=off[i:i+2];b[40+i]=f((g[0]*x+g[2]*y)*scale/384);b[41+i]=f(-(g[1]*x+g[3]*y)*scale/216)
                    r=list(map(f,[m[0]*scale/384,m[2]*scale/384,(m[0]*ox+m[2]*oy+m[4])*scale/384,-m[1]*scale/216,-m[3]*scale/216,-(m[1]*ox+m[3]*oy+m[5])*scale/216]))
                    for (x,y),(ex,ey) in zip(xy,old(ax,ay,g,m,xy,xy,off)):
                        x,y=f(x-ox),f(y-oy)
                        if any(sum(abs(a[k+j])*abs(z) for j,z in enumerate([x,y,1]))>2 for k in [0,4]):continue
                        ix,u,tu,su=search(b[:nx],dot(a[:3],x,y));iy,v,tv,sv=search(b[20:20+ny],dot(a[4:7],x,y))
                        self.assertLessEqual(max(su,sv),4)
                        if any(min(abs(t-.0001),abs(t-.9999))<3e-5 for t in (tu,tv)):continue
                        j=40+2*(iy*nx+ix)
                        got=[f(dot(r[k*3:k*3+3],x,y)+mix(mix(b[j+k],b[j+2+k],u),mix(b[j+2*nx+k],b[j+2*nx+2+k],u),v)) for k in range(2)]
                        expected=[(m[0]*ex+m[2]*ey+m[4])*scale/384,-(m[1]*ex+m[3]*ey+m[5])*scale/216]
                        err=max(abs(x-y) for x,y in zip(got,expected));worst=max(worst,err);self.assertLess(err,5e-6);n+=1
        self.assertEqual(len(shapes),207);self.assertGreater(n,10000);print('PMDD grid:',n,'vertices, shapes',len(shapes),'max error',worst)
    def test_dense_welding(self):
        rng=random.Random(1695);n=0;worst=0.
        for count in range(37,161):
            base=[[rng.uniform(-.005,.005) for k in range(2)] for i in range(20)]
            terms=[(rng.randrange(len(base)),[rng.uniform(-.005,.005) for k in range(2)],rng.random()) for _ in range(count)]
            expected=[v[:] for v in base]
            for i,q,w in terms:
                for k in range(2):expected[i][k]+=(q[k]-base[i][k])*w
            for p,q in zip(gather(base,terms),expected):
                err=max(abs(x-y) for x,y in zip(p,q));worst=max(worst,err);self.assertLess(err,5e-6);n+=1
        print('PMDD dense weld:',n,'vertices; max error',worst)
    def test_layout_and_wiring(self):
        b=[0.]*640;b[16]=1;b[36]=1;b[617]=.1
        body=bytes(24*3+12*9);raw=b'PMDD'+struct.pack('<QII',1,320,180)+body+bytes(3*800)+struct.pack('<640f',*b)+bytes(2*2560)
        self.assertEqual(len(raw),20+9*12+3*(24+3360));self.assertEqual(struct.unpack_from('<f',raw,20+len(body)+3*800+617*4)[0],f(.1))
        for file,tokens in {'Flutter/lib/puppet_affine659.dart':['slots=large?20:wide?8:4','large695:large?block:null','0x44444d50','largeBlocks.length*2560'],'Flutter/lib/puppet_pose606.dart':['spec.x.length<=17&&spec.y.length<=17'],'Flutter/lib/puppet_weld_gpu694.dart':['capacity = 6000','if (n > 160)','weldTerms733: Float32List.fromList(encoded)'],'Flutter/lib/puppet_welding673.dart':['terms.length<6000'],'Core/avs_core/src/puppet_mesh653.rs':['b"PMDD"','b"PMDE"','validate_large695','invalid PMDD vertex index','validate_dynamic_weld733','dynamicWeld733{if r.rest.len()<fixed_len+geometries*4'],'Core/avs_core/src/gpu_pose_stream716.rs':['chain(large.iter())','[u32;848]'],'Core/avs_core/src/gpu_puppet653.rs':['uniform_words716(affine,grid,&lattice,&wide_lattice,large695,threshold)','&p.large695','&m.large695'],'Core/avs_core/src/gpu_puppet653.wgsl':['large695:array<vec4<f32>,160>','grid_u.w==9.0','grid_u.w==10.0','large_cell695(5u']}.items():
            for token in tokens:self.assertIn(token,(ROOT/file).read_text())
if __name__=='__main__':unittest.main(verbosity=2)
