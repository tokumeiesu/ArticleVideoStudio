"""Independent KRA fixture/reference checks; not a Dart execution test."""
import unittest,zipfile,struct,zlib,xml.etree.ElementTree as ET,pathlib
ROOT=pathlib.Path(__file__).resolve().parents[1]
FIX=ROOT/'Tests/fixtures/niji633_layers.kra'
N=4096

def run_lzf(value,count):
    out=bytearray([0,value]);count-=1
    while count>=3:
        n=min(count,264);l=n-2
        out.extend([l<<5,0] if l<7 else [224,l-7,0]);count-=n
    if count:out.extend([count-1]+[value]*count)
    return out

def fixture():
    xml='''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE DOC PUBLIC '-//KDE//DTD krita 2.0//EN' 'http://www.krita.org/DTD/krita-2.0.dtd'>
<DOC><IMAGE name="Art" width="128" height="96" colorspacename="RGBA"><layers>
<layer name="顔" nodetype="grouplayer" opacity="255" visible="1" compositeop="normal"><layers>
<layer name="Eye" nodetype="paintlayer" filename="layer2" x="5" y="-3" opacity="128" visible="1" compositeop="normal"/>
<layer name="Hidden" nodetype="paintlayer" filename="layer3" visible="0" opacity="255"/>
</layers></layer><layer name="Body" nodetype="paintlayer" filename="layer1" x="0" y="4" visible="1" opacity="255"/>
</layers></IMAGE></DOC>'''
    header=b'VERSION 2\nTILEWIDTH 64\nTILEHEIGHT 64\nPIXELSIZE 4\nDATA 1\n'
    raw=bytearray(N*4);raw[4*(2*64+3):4*(2*64+3)+4]=bytes([11,22,33,255])
    compressed=b''.join(run_lzf(v,N) for v in [3,7,231,200]);assert len(compressed)<N*4
    with zipfile.ZipFile(FIX,'w',zipfile.ZIP_DEFLATED) as z:
        z.writestr('mimetype','application/x-krita',compress_type=zipfile.ZIP_STORED);z.writestr('maindoc.xml',xml)
        for name,x,y,payload in [('layer1',0,0,b'\1'+compressed),('layer2',-64,64,b'\0'+raw),('layer3',0,0,b'\0'+bytes(N*4))]:
            z.writestr('Art/layers/'+name,header+f'{x},{y},LZF,{len(payload)}\n'.encode()+payload);z.writestr('Art/layers/'+name+'.defaultpixel',bytes(4))

def decode_reference(payload):
    out=bytearray();i=0
    while i<len(payload):
        c=payload[i];i+=1
        if c<32:
            n=c+1;assert i+n<=len(payload);out+=payload[i:i+n];i+=n
        else:
            n=c>>5
            if n==7:n+=payload[i];i+=1
            d=((c&31)<<8)+payload[i]+1;i+=1
            assert 0<d<=len(out)
            for _ in range(n+2):out.append(out[-d])
        assert len(out)<=N*4
    assert len(out)==N*4
    return out

class KRA633(unittest.TestCase):
    def test_fixture_tree(self):
        with zipfile.ZipFile(FIX) as z:
            self.assertIsNone(z.testzip());self.assertEqual(z.read('mimetype'),b'application/x-krita')
            layers=ET.fromstring(z.read('maindoc.xml')).find('IMAGE/layers');self.assertEqual([e.get('name') for e in layers],['顔','Body']);self.assertEqual([e.get('name') for e in layers[0].find('layers')],['Eye','Hidden'])
    def test_compressed_planes(self):
        with zipfile.ZipFile(FIX) as z:
            payload=z.read('Art/layers/layer1').split(b'\n',6)[-1];self.assertEqual(payload[0],1);a=decode_reference(payload[1:]);self.assertEqual(a,bytes([3])*N+bytes([7])*N+bytes([231])*N+bytes([200])*N)
    def test_signed_tile_offset_and_crop(self):
        with zipfile.ZipFile(FIX) as z:
            raw=z.read('Art/layers/layer2').split(b'\n',6)[-1];self.assertEqual(raw[0],0);p=raw[1:];visible=[i for i in range(N) if p[4*i+3]];self.assertEqual(visible,[131]);i=visible[0];self.assertEqual((p[4*i+2],p[4*i+1],p[4*i],p[4*i+3]),(33,22,11,255));self.assertEqual((-64+i%64+5+.5-64,64+i//64-3+.5-48),(-119.5,15.5))
    def test_source_integration(self):
        s=(ROOT/'Flutter/lib/puppet_kra633.dart').read_text();d=(ROOT/'Flutter/lib/puppet_docks.dart').read_text();self.assertIn('DeckZip560(bytes)',s);self.assertIn('PuppetDocument.parse(model)',s);self.assertIn('nontransparent default pixel',s);self.assertIn('Isolate.run(()=>PuppetKra633.convert(bytes,name))',d);self.assertIn('current.puppet!.create!(converted,name,folder,revision)',d)

if __name__=='__main__':
    import sys
    if '--fixture' in sys.argv:fixture();sys.argv.remove('--fixture')
    unittest.main()
