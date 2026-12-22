"""Independent reference checks of the supplied upstream INP1 fixtures and 606 source wiring.
Not a Flutter/Rust execution test. Pass the user-supplied SDK ZIP for fixture tests.
"""
import io,json,struct,sys,zipfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

def parse(b):
    assert b[:8]==b'TRNSRTS\0'
    size=struct.unpack_from('>I',b,8)[0];root=json.loads(b[12:12+size]);tail=b[12+size:]
    assert tail[:8]==b'TEX_SECT';n=struct.unpack_from('>I',tail,8)[0];pos=12;textures=[]
    for _ in range(n):
        length=struct.unpack_from('>I',tail,pos)[0];fmt=tail[pos+4];pos+=5;assert pos+length<=len(tail);textures.append((fmt,tail[pos:pos+length]));pos+=length
    ext=tail[pos:];assert not ext or ext[:8]==b'EXT_SECT'
    return root,tail,textures,ext

def write(root,tail):
    payload=json.dumps(root,separators=(',',':'),ensure_ascii=False).encode();return b'TRNSRTS\0'+struct.pack('>I',len(payload))+payload+tail

def tga(b):
    w,h=struct.unpack_from('<HH',b,12);s=b[16]//8;pos=18+b[0];out=bytearray(w*h*4);i=0
    assert b[2] in (2,10) and s in (3,4) and b[1]==0
    def emit(p):
        nonlocal i
        assert p+s<=len(b) and i<w*h
        row,col=divmod(i,w);y=row if b[17]&32 else h-1-row;x=w-1-col if b[17]&16 else col;o=(y*w+x)*4
        blue,green,red=b[p:p+3];a=b[p+3] if s==4 else 255;out[o:o+4]=bytes(((red*a+127)//255,(green*a+127)//255,(blue*a+127)//255,a));i+=1
    while i<w*h:
        if b[2]==2:emit(pos);pos+=s;continue
        packet=b[pos];pos+=1;n=(packet&127)+1;assert n<=w*h-i
        if packet&128:
            for _ in range(n):emit(pos)
            pos+=s
        else:
            for _ in range(n):emit(pos);pos+=s
    return w,h,out

class Tests(unittest.TestCase):
    def test_source_contract(self):
        lib=ROOT/'Flutter/lib';core=(ROOT/'Core/avs_core/src/lib.rs').read_text();p=(lib/'puppet_docks.dart').read_text();d=(lib/'puppet_document.dart').read_text();main=(lib/'main.dart').read_text();w=(lib/'workspace_contract.dart').read_text()
        self.assertIn("'2Dモデリング':['素材プール','2Dモデリング','タイムライン']",w)
        for token in ('PuppetModeling606','Nodes','Parameters','Inspector','Tool Settings','History / Tracking','appendImage','autoPlaceCommand','changeFolderFocus'):
            self.assertIn(token,p)
        for token in ('create_puppet_placement606','append_texture',"'inx':'puppet'"):
            self.assertIn(token,main)
        self.assertIn('CreatePuppetPlacement606',core);self.assertIn('validate_append',core);self.assertIn('textureFormats',d)
    def test_synthetic_tga(self):
        header=bytearray(18);header[2]=10;struct.pack_into('<HH',header,12,2,1);header[16]=32;header[17]=32
        self.assertEqual(tga(header+bytes([129,10,20,30,128]))[2],bytes([15,10,5,128])*2)
        with self.assertRaises(AssertionError):tga(header+bytes([130,10,20,30,128]))
    def test_real_sdk(self):
        if not SDK:self.skipTest('upstream zip not supplied')
        from PIL import Image,ImageChops
        with zipfile.ZipFile(SDK) as z:
            for name in ('empty08.inx','ada-static.inx'):
                b=z.read('inochi2d-main/examples/'+name);root,tail,tex,ext=parse(b);self.assertIsInstance(root['nodes'],dict);root['nodes']['name']='Roundtrip';r,t,textures,e=parse(write(root,tail));self.assertEqual(r['nodes']['name'],'Roundtrip');self.assertEqual(t,tail);self.assertEqual(textures,tex);self.assertEqual(e,ext)
                if name.startswith('ada'):
                    fmt,blob=tex[0];self.assertEqual(fmt,1);w,h,rgba=tga(blob);self.assertEqual((w,h),(2894,4093));reference=Image.open(io.BytesIO(blob)).convert('RGBA');self.assertEqual(reference.size,(w,h));
                    # Compare premultiplied pixels, including every scan line, using Pillow native operations.
                    rr,gg,bb,aa=reference.split();from PIL import ImageMath
                    channels=[ImageMath.unsafe_eval('(convert(c,"I")*convert(a,"I")+127)/255',c=c,a=aa).convert('L') for c in (rr,gg,bb)]
                    expected=Image.merge('RGBA',(*channels,aa));self.assertEqual(bytes(rgba),expected.tobytes())
                    png=io.BytesIO();Image.new('RGBA',(2,2),(255,0,0,255)).save(png,format='PNG');data=png.getvalue();prefix=12+sum(5+len(t) for _,t in tex);newtail=tail[:8]+struct.pack('>I',len(tex)+1)+tail[12:prefix]+struct.pack('>I',len(data))+b'\0'+data+tail[prefix:];_,_,tt,ee=parse(write(root,newtail));self.assertEqual(tt[:-1],tex);self.assertEqual(tt[-1],(0,data));self.assertEqual(ee,ext)
SDK=sys.argv.pop(1) if len(sys.argv)>1 and sys.argv[1].endswith('.zip') else None
if __name__=='__main__':unittest.main(verbosity=2)
