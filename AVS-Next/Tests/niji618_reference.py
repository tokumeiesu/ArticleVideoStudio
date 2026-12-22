"""Independent binary fixture and geometry reference checks (not native execution)."""
from pathlib import Path
import struct, unittest, zipfile
ROOT=Path(__file__).resolve().parents[1]
FIX=ROOT/'Tests/fixtures/niji618_groups.psd'
def pack(fmt,*v):return struct.pack('>'+fmt,*v)
def block(v):return pack('I',len(v))+v
def record(name,kind=0,hidden=False,opacity=255):
    tag=name.encode('ascii'); pas=bytes([len(tag)])+tag;pas+=b'\0'*(-len(pas)%4)
    extra=block(b'')+block(b'')+pas
    if kind:extra+=b'8BIMlsct'+block(pack('I',kind)+(b'8BIMpass' if kind in (1,2) else b''))
    if kind: rect=pack('iiiiH',0,0,0,0,0);pixels=b''
    else:
        rect=pack('iiiiH',0,0,2,2,4)+b''.join(pack('hI',i,6) for i in (0,1,2,-1));pixels=b''.join(pack('H',0)+bytes([c]*4) for c in (11,22,33,255))
    return rect+b'8BIM'+(b'pass' if kind in (1,2) else b'norm')+bytes([opacity,0,2 if hidden else 0,0])+block(extra),pixels

def fixture(records):
    rr,pp=zip(*records);info=pack('h',len(rr))+b''.join(rr)+b''.join(pp);info+=b'\0'*(-len(info)%2)
    return b'8BPS'+pack('H',1)+bytes(6)+pack('HIIHH',3,2,2,8,3)+block(b'')+block(b'')+block(block(info)+block(b''))+pack('H',0)+bytes(12)

def reference_tree(blob):
    p=26
    def take(n):
        nonlocal p
        v=blob[p:p+n];p+=n;assert len(v)==n;return v
    def u(n=4):return int.from_bytes(take(n),'big')
    for _ in range(2):take(u())
    u();u();n=u(2);stack=[[]]
    for _ in range(n):
        take(16);channels=u(2);take(channels*6);take(8);opacity,_,flags,_=take(4);extra=take(u());k=8;length=extra[k];name=extra[k+1:k+1+length].decode();k+=((length+1+3)//4)*4
        section=int.from_bytes(extra[k+12:k+16],'big') if extra[k:k+8]==b'8BIMlsct' else 0
        if section in (1,2):
            item={'name':name,'visible':not bool(flags&2),'children':[]};stack[-1].append(item);stack.append(item['children'])
        elif section==3:
            if len(stack)==1:raise ValueError('unbalanced')
            stack.pop()
        else:stack[-1].append({'name':name,'opacity':opacity})
    if len(stack)!=1:raise ValueError('unbalanced')
    def reverse(a):
        for x in a:
            if 'children' in x:reverse(x['children'])
        a.reverse()
    reverse(stack[0]);return stack[0]

def alpha_cells(points,w,h,n):
    import math
    return [any(max(0,math.floor(x*w/n)-1)<=px<min(w,math.ceil((x+1)*w/n)+1) and max(0,math.floor(y*h/n)-1)<=py<min(h,math.ceil((y+1)*h/n)+1) for px,py in points) for y in range(n) for x in range(n)]
class Test(unittest.TestCase):
    def test_fixture(self):
        tree=reference_tree(FIX.read_bytes());self.assertEqual([x['name'] for x in tree],['Bottom','Outer']);outer=tree[1];self.assertFalse(outer['visible']);self.assertEqual([x['name'] for x in outer['children']],['Face','Inner']);self.assertEqual(outer['children'][1]['children'][0],{'name':'Eye','opacity':128})
    def test_bad_folder(self):
        with self.assertRaises(ValueError):reference_tree(fixture([record('Outer',1),record('Face')]))
    def test_alpha(self):
        self.assertEqual(sum(alpha_cells([(16,16)],64,64,4)),4);self.assertEqual(sum(alpha_cells([(32,32)],64,64,8)),4);self.assertFalse(any(alpha_cells([],64,64,4)));self.assertTrue(all(alpha_cells([(x,y) for x in range(4) for y in range(4)],4,4,4)))
    def test_wiring(self):
        psd=(ROOT/'Core/avs_core/src/photo_psd.rs').read_text();dart=(ROOT/'Flutter/lib/puppet_docks.dart').read_text();auto=(ROOT/'Flutter/lib/puppet_automesh618.dart').read_text()
        for t in ['decode618(bytes,false)','decode618(&bytes,true)','Group618::Header','stack.len()==1','"type":"Node"','opacity==255']:self.assertIn(t,psd)
        for t in ['AutoMesh / Alpha Grid','Isolate.run(()=>PuppetAutoMesh618.cells','current.snapshot[\'revision\']!=rev','current.puppet!.save(next.encode()']:self.assertIn(t,dart)
        for t in ['PuppetGrid611.allowed','rgba[(py*w+px)*4+3]!=0','map.putIfAbsent','doc.changed']:self.assertIn(t,auto)
    def test_upstream(self):
        with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
            base='nijigenerate-main/source/nijigenerate/'
            s=z.read(base+'io/psd.d').decode();self.assertIn('validHierarchy',s);self.assertIn('LayerType.SectionDivider',s)
            s=z.read(base+'viewport/vertex/automesh/grid.d').decode();self.assertIn('maskThreshold',s);self.assertIn('getAlphaInput(target)',s)
if __name__=='__main__':unittest.main(verbosity=2)
