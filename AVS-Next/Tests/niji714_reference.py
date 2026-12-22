"""Independent byte-level topology/UV reference, not Rust or GPU execution."""
import random,struct,unittest
from pathlib import Path
from niji658_reference import split,merge,positions
from niji657_reference import packet,TRI
ROOT=Path(__file__).resolve().parents[1]

def words(b):
    at=16;out=[]
    def geom(n,k):
        nonlocal at
        uv=b''.join(b[i+8:i+16] for i in range(at,at+n*20,20));at+=n*20
        idx=b[at:at+k*4];at+=k*4;out.append((uv,idx))
    for _ in range(struct.unpack_from('<I',b,12)[0]):
        _,n,k,m,_=struct.unpack_from('<QIIII',b,at);at+=24;geom(n,k)
        for _ in range(m):
            _,_,n,k,_=struct.unpack_from('<QIIId',b,at);at+=28;geom(n,k)
    assert at==len(b)
    return tuple(out)

class Tests(unittest.TestCase):
    def test_static_words_survive_dynamic(self):
        rng=random.Random(714);template,_=split(packet());static=words(template);total=0
        for i in range(1000):
            dx,dy,a=rng.uniform(-4,4),rng.uniform(-4,4),rng.random()
            b=packet([[x+dx,y+dy,u,v,a] for x,y,u,v,_ in TRI]);t,d=split(b)
            self.assertEqual(t,template);self.assertEqual(words(merge(t,d)),static)
            total+=sum(len(uv)+len(idx) for uv,idx in static)
        print('reference frames',1000,'static words byte volume',total)
    def test_seams_signed_zero_and_index_order(self):
        t,_=split(packet());b=bytearray(t);at=positions(b)[0]
        struct.pack_into('<I',b,at+8,0x80000000);self.assertNotEqual(words(b),words(t))
        b=bytearray(t);# swap the first two indices (valid but different triangle order)
        n=struct.unpack_from('<I',b,24)[0];at=40+n*20;b[at:at+8]=b[at+4:at+8]+b[at:at+4];self.assertNotEqual(words(b),words(t))
        self.assertIn((b'',b''),words(t))
    def test_wiring_and_validation(self):
        r=(ROOT/'Core/avs_core/src/puppet_mesh653.rs').read_text();g=(ROOT/'Core/avs_core/src/gpu_puppet653.rs').read_text()
        for s in ['indices:Vec<Arc<[u32]>>','uv714:Vec<Arc<[u32]>>','uv_key658(v)).collect()','template.uv714.clone()','frame_shared714(input,Some(indices),Some(uv714))','valid_geometry657(&p.vertices,pi.as_deref())','valid_geometry657(&m.vertices,mi.as_deref())','key.len()!=v.len()*2','r.topologies658.remove(&id)','Arc::ptr_eq(&p.uv714,&q.uv714)']:self.assertIn(s,r)
        for s in ['let used_uv:HashSet<&[u32]>','uv_buffers[uv714]','make_draw(&p.vertices,&p.uv714','make_draw(&m.vertices,&m.uv714','UV_BUDGET658','INDEX_BUDGET657']:self.assertIn(s,g)
        self.assertNotIn('uv_key658(',g);self.assertEqual(r.count('frame_shared714(input,Some(indices),Some(uv714))'),2)
if __name__=='__main__':unittest.main(verbosity=2)
