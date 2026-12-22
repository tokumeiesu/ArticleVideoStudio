"""Independent affine and PMD4 reference checks (not shader execution)."""
import math, random, struct, unittest
from pathlib import Path
from niji657_reference import packet, decode
from niji658_reference import split, positions
ROOT=Path(__file__).resolve().parents[1]
def f32(x):return struct.unpack('<f',struct.pack('<f',x))[0]
def project(rows,xy):return tuple(sum(a*b for a,b in zip(rows[i:i+3],(*xy,1))) for i in (0,3))
def gpu(rows,xy):
    x,y=map(f32,xy);r=list(map(f32,rows))
    return tuple(f32(f32(f32(r[i]*x)+f32(r[i+1]*y))+r[i+2]) for i in (0,3))
def make():
    t,d=split(packet()); offsets=positions(t);body=bytearray();at=16;index=0
    def geom(n,k):
        nonlocal at,index
        body.extend(struct.pack('<6f',.25,.125,.3,-.2,.5,-.1))
        body.extend(d[20+index*12:20+(index+n)*12]);index+=n;at+=n*20+k*4
    for _ in range(struct.unpack_from('<I',t,12)[0]):
        _,n,k,m,_=struct.unpack_from('<QIIII',t,at);at+=24;geom(n,k)
        for _ in range(m):
            _,_,n,k,_=struct.unpack_from('<QIIId',t,at);at+=28;geom(n,k)
    return t,b'PMD4'+d[4:20]+body

def decode_affine(t,b):
    decode(t); at=16; pos=20;out=[]
    if len(b)<20 or b[:4]!=b'PMD4' or struct.unpack_from('<QII',b,4)!=(7,320,180):raise ValueError('header')
    def geom(n,k):
        nonlocal at,pos
        rows=struct.unpack_from('<6f',b,pos);pos+=24
        vertices=[struct.unpack_from('<3f',b,pos+i*12) for i in range(n)];pos+=n*12;at+=n*20+k*4
        if any(not math.isfinite(x) or abs(x)>1e8 for x in rows):raise ValueError('matrix')
        if any(not all(math.isfinite(x) for x in v) or max(abs(v[0]),abs(v[1]))>1e8 or not 0<=v[2]<=1 for v in vertices):raise ValueError('vertex')
        mx=max((abs(v[0]) for v in vertices),default=0);my=max((abs(v[1]) for v in vertices),default=0)
        if any(abs(rows[i])*mx+abs(rows[i+1])*my+abs(rows[i+2])>16.0001 for i in (0,3)):raise ValueError('precision')
        out.append([project(rows,v[:2]) for v in vertices])
    for _ in range(struct.unpack_from('<I',t,12)[0]):
        _,n,k,m,_=struct.unpack_from('<QIIII',t,at);at+=24;geom(n,k)
        for _ in range(m):
            _,_,n,k,_=struct.unpack_from('<QIIId',t,at);at+=28;geom(n,k)
    if pos!=len(b):raise ValueError('length')
    return out
class Tests(unittest.TestCase):
    def test_affine_projection(self):
        rng=random.Random(659)
        for _ in range(3000):
            a,b,c,d=[rng.uniform(-2,2) for _ in range(4)];tx,ty,cx,cy=[rng.uniform(-200,200) for _ in range(4)];scale=rng.uniform(.01,3);ox,oy,x,y=[rng.uniform(-100,100) for _ in range(4)]
            sx,sy=scale/384,-scale/216;rows=[a*sx,c*sx,(a*ox+c*oy+tx-cx)*sx,b*sy,d*sy,(b*ox+d*oy+ty-cy)*sy]
            expected=((a*x+c*y+tx-cx)*sx,(b*x+d*y+ty-cy)*sy)
            for old,new,rounded in zip(expected,project(rows,(x-ox,y-oy)),gpu(rows,(x-ox,y-oy))):self.assertAlmostEqual(old,new,places=12);self.assertLess(abs(old-rounded),1e-5)
    def test_index_identity(self):
        rng=random.Random(660)
        for _ in range(1000):
            src=[rng.randrange(4) for _ in range(30)];indices=[rng.randrange(30) for _ in range(90)];mapping={};unique=[];compact=[]
            for i in indices:
                if i not in mapping:mapping[i]=len(unique);unique.append(src[i])
                compact.append(mapping[i])
            self.assertEqual([unique[i] for i in compact],[src[i] for i in indices]);self.assertEqual(len(unique),len(set(indices)))
    def test_packet_and_reject(self):
        t,b=make();result=decode_affine(t,b);self.assertEqual(result[0],result[2]);self.assertEqual(result[1],[])
        for n in range(len(b)):
            with self.assertRaises((ValueError,struct.error)):decode_affine(t,b[:n])
        for offset,val in [(20,0x7fc00000),(24,0x7f800000),(28,0x44000000),(52,0x40000000)]:
            c=bytearray(b);struct.pack_into('<I',c,offset,val)
            with self.assertRaises((ValueError,struct.error)):decode_affine(t,c)
        with self.assertRaises(ValueError):decode_affine(t,b+b'\0')
    def test_source_and_fixture(self):
        t,b=make();self.assertEqual(b.hex(),(ROOT/'Tests/niji659_affine.hex').read_text().strip())
        g=(ROOT/'Core/avs_core/src/gpu_puppet653.rs').read_text();w=(ROOT/'Core/avs_core/src/gpu_puppet653.wgsl').read_text();r=(ROOT/'Core/avs_core/src/puppet_mesh653.rs').read_text();f=(ROOT/'Flutter/lib/puppet_frame647.dart').read_text();d=(ROOT/'Flutter/lib/puppet_affine659.dart').read_text()
        for x in ['p.affine659','m.affine659','binding:5','puppet affine rows']:self.assertIn(x,g)
        for x in ['dot(affine659.row_x.xyz,p)','dot(affine659.row_y.xyz,p)']:self.assertIn(x,w)
        for x in ['IDENTITY659','read_affine659','PMD4 precision bound']:self.assertIn(x,r)
        for x in ['_plan664.resolve(pose,source.doc)','affineFrame659','buildBlend655']:self.assertIn(x,f)
        self.assertIn('PuppetMeshPlan653.buildAffine659(pose.document,framing',(ROOT/'Flutter/lib/puppet_mesh653.dart').read_text())
        for x in ['map.putIfAbsent(i','bound>16','0x34444d50']:self.assertIn(x,d)
        for os in ['ios','macos']:self.assertIn('-Wl,-u,_avs_next_puppet_mesh_affine659',(ROOT/f'Adapters/Apple/avs_native/{os}/avs_native.podspec').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
