"""Independent PMB2/PMD3 byte reconstruction reference; not Dart/Rust execution."""
import random, struct, unittest
from pathlib import Path
from niji657_reference import packet, decode, TRI
ROOT=Path(__file__).resolve().parents[1]

def positions(b):
    at=16; offsets=[]
    def geom(n,k):
        nonlocal at
        offsets.extend(range(at,at+n*20,20));at+=n*20+k*4
    for _ in range(struct.unpack_from('<I',b,12)[0]):
        _,n,k,m,_=struct.unpack_from('<QIIII',b,at);at+=24;geom(n,k)
        for _ in range(m):
            _,_,n,k,_=struct.unpack_from('<QIIId',b,at);at+=28;geom(n,k)
    if at!=len(b):raise ValueError('length')
    return offsets

def split(b,token=7):
    decode(b);t=bytearray(b);struct.pack_into('<II',t,4,320,180);d=bytearray(b'PMD3'+struct.pack('<Q',token)+b[4:12])
    for at in positions(b):
        d+=b[at:at+8]+b[at+16:at+20];t[at:at+8]=bytes(8);t[at+16:at+20]=bytes(4)
    return bytes(t),bytes(d)

def merge(t,d,token=7):
    decode(t);p=positions(t)
    if len(d)!=20+len(p)*12 or d[:4]!=b'PMD3' or struct.unpack_from('<Q',d,4)[0]!=token:raise ValueError('invalid dynamic')
    if t[4:12]!=struct.pack('<II',320,180) or any(t[at:at+8]!=bytes(8) or t[at+16:at+20]!=bytes(4) for at in p):raise ValueError('invalid template')
    b=bytearray(t);b[4:12]=d[12:20]
    for i,at in enumerate(p):b[at:at+8]=d[20+i*12:28+i*12];b[at+16:at+20]=d[28+i*12:32+i*12]
    decode(b);return bytes(b)

class Tests(unittest.TestCase):
    def test_roundtrip(self):
        rng=random.Random(658)
        for _ in range(1000):
            dx,dy,a=rng.uniform(-5,5),rng.uniform(-5,5),rng.random()
            b=packet([[x+dx,y+dy,u,v,a] for x,y,u,v,_ in TRI]);t,d=split(b)
            self.assertEqual(merge(t,d),b)
            self.assertEqual(t,split(packet())[0])
            self.assertEqual(len(d),20+8*12)
    def test_static_changes_and_resolution(self):
        b=packet();t,d=split(b)
        c=bytearray(b);struct.pack_into('<II',c,4,1920,1080);t2,d2=split(c);self.assertEqual(t,t2);self.assertEqual(merge(t,d2),bytes(c))
        for offset,value in [(16,5),(36,9),(48,0x3f000000),(120,1)]:
            c=bytearray(b);struct.pack_into('<I',c,offset,value);self.assertNotEqual(split(c)[0],t)
    def test_bad_packets(self):
        t,d=split(packet())
        for i in range(len(d)):
            with self.assertRaises((ValueError,struct.error)):merge(t,d[:i])
        for offset,value in [(0,0),(4,8),(12,0),(20,0x7fc00000),(28,0x40000000)]:
            a=bytearray(d);struct.pack_into('<I',a,offset,value)
            with self.assertRaises((ValueError,struct.error)):merge(t,a)
        with self.assertRaises(ValueError):merge(t,d+b'\0')
        c=bytearray(t);struct.pack_into('<I',c,40,0x3f000000)
        with self.assertRaises(ValueError):merge(c,d)
    def test_fixture_wiring(self):
        t,d=split(packet());self.assertEqual(t.hex(),(ROOT/'Tests/niji658_topology.hex').read_text().strip());self.assertEqual(d.hex(),(ROOT/'Tests/niji658_dynamic.hex').read_text().strip())
        r=(ROOT/'Core/avs_core/src/puppet_mesh653.rs').read_text();g=(ROOT/'Core/avs_core/src/gpu_puppet653.rs').read_text();f=(ROOT/'Flutter/lib/puppet_mesh653.dart').read_text();c=(ROOT/'Flutter/lib/puppet_frame647.dart').read_text()
        for x in ['topologies658','TOPOLOGY_BUDGET658','missing topology lease','template.vertices*12','frame_shared714(input,Some(indices),Some(uv714))','r.topologies658.remove(&id)']:self.assertIn(x,r)
        for x in ['UV_BUDGET658','uv714','array_stride:12','array_stride:8','uv_buffers658']:self.assertIn(x,g)
        self.assertEqual(g.count('pass.set_vertex_buffer(1,uv.slice(..))'),3)
        for x in ['PuppetMeshStatic658.same','_dynamic658','PuppetMeshWire657.encode']:self.assertIn(x,f)
        self.assertIn('_topology658.clear(meshStore!.release)',c)
        for os in ['ios','macos']:
            s=(ROOT/f'Adapters/Apple/avs_native/{os}/avs_native.podspec').read_text()
            for x in ['topology658','dynamic658']:self.assertIn('-Wl,-u,_avs_next_puppet_mesh_'+x,s)
if __name__=='__main__':unittest.main(verbosity=2)
