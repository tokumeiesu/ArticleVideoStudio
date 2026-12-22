"""Independent byte-level reconstruction reference, not execution of Rust."""
import random, struct, unittest
from pathlib import Path
from niji658_reference import split, merge, positions
from niji657_reference import packet, TRI
from niji659_reference import make, decode_affine
ROOT=Path(__file__).resolve().parents[1]

def direct(uv, pose):
    if len(uv)%8 or len(pose)!=len(uv)//8*12:raise ValueError('length')
    return b''.join(pose[i*12:i*12+8]+uv[i*8:i*8+8]+pose[i*12+8:i*12+12] for i in range(len(uv)//8))

class Tests(unittest.TestCase):
    def test_fixture_and_random_pose(self):
        rng=random.Random(715);total=0
        for _ in range(1000):
            b=packet([[x+rng.uniform(-4,4),y+rng.uniform(-4,4),u,v,rng.random()] for x,y,u,v,_ in TRI]);t,d=split(b)
            offsets=positions(t);uv=b''.join(t[i+8:i+16] for i in offsets)
            expected=b''.join(merge(t,d)[i:i+20] for i in offsets)
            self.assertEqual(direct(uv,d[20:]),expected);total+=len(expected)
        print('reference frames=1000 full vertex bytes=',total)
    def test_words_and_empty(self):
        uv=struct.pack('<II',0x80000000,0x3f800000);pose=struct.pack('<III',0x80000000,0x40000000,0x3f400000)
        self.assertEqual(direct(uv,pose),pose[:8]+uv+pose[8:]);self.assertEqual(direct(b'',b''),b'')
        for n in range(len(pose)):
            with self.assertRaises(ValueError):direct(uv,pose[:n])
        with self.assertRaises(ValueError):direct(uv[:-1],pose)
    def test_affine_draw_order(self):
        t,b=make();at=16;pos=20;counts=[];total=0
        def geom(n,k):
            nonlocal at,pos,total
            uv=b''.join(t[i+8:i+16] for i in range(at,at+n*20,20));pose=b[pos+24:pos+24+n*12];got=direct(uv,pose)
            for i in range(n):self.assertEqual(got[i*20+8:i*20+16],uv[i*8:i*8+8]);self.assertEqual(got[i*20:i*20+8]+got[i*20+16:i*20+20],pose[i*12:i*12+12])
            counts.append(n);total+=len(got);at+=n*20+k*4;pos+=24+n*12
        for _ in range(struct.unpack_from('<I',t,12)[0]):
            _,n,k,m,_=struct.unpack_from('<QIIII',t,at);at+=24;geom(n,k)
            for _ in range(m):
                _,_,n,k,_=struct.unpack_from('<QIIId',t,at);at+=28;geom(n,k)
        self.assertEqual(pos,len(b));self.assertEqual(at,len(t));self.assertEqual(counts,[4,0,4]);self.assertEqual(total,160);self.assertEqual(len(decode_affine(t,b)),3)
    def test_source_wiring(self):
        r=(ROOT/'Core/avs_core/src/puppet_mesh653.rs').read_text()
        self.assertNotIn('template.input.clone()',r);self.assertIn('struct Topology658{parts:Vec<TopologyPart715>',r)
        self.assertEqual(r.count('template.decode_input715(width,height,'),2)
        for s in ['f32::from_bits(pair[0])','f32::from_bits(pair[1])','valid_geometry657(&p.vertices,pi.as_deref())','valid_geometry657(&m.vertices,mi.as_deref())','PMD4 precision bound','TOPOLOGY_BUDGET658','frame_shared714(input,Some(indices),Some(uv714))']:self.assertIn(s,r)
if __name__=='__main__':unittest.main(verbosity=2)
