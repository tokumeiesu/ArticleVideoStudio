"""Upstream extension framing and ratio reference + static end-to-end wiring checks.
Does not execute the Dart implementation or GPU renderer."""
import json, math, struct, unittest, zipfile, sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

def word(n):return struct.pack('>I',n)
def make(root,extensions):
    raw=json.dumps(root).encode();return b'TRNSRTS\0'+word(len(raw))+raw+b'TEX_SECT'+word(0)+b'EXT_SECT'+word(len(extensions))+b''.join(word(len(k.encode()))+k.encode()+word(len(v))+v for k,v in extensions.items())
def parse(b):
    assert b[:8]==b'TRNSRTS\0';size=struct.unpack_from('>I',b,8)[0];start=12+size;pos=start
    def get(n):
        nonlocal pos
        assert 0<=n<=len(b)-pos;v=b[pos:pos+n];pos+=n;return v
    def u32():return struct.unpack('>I',get(4))[0]
    assert get(8)==b'TEX_SECT'
    for _ in range(u32()):n=u32();get(1+n)
    assert get(8)==b'EXT_SECT';ext={}
    for _ in range(u32()):k=get(u32()).decode();assert k not in ext;ext[k]=get(u32())
    assert pos==len(b);return json.loads(b[12:start]),b[start:],ext

def ratio(src,lo,hi,a,b,inverse=False,level=0,old=0,dt=0.033):
    t=max(0,min(1,(src-lo)/(hi-lo)));t=1-t if inverse else t
    if level:t=round((t+(old-t)*.001**(dt*(11-level)))*10000)/10000
    return a+(b-a)*t

class Test(unittest.TestCase):
    def test_extension_and_unknown_bytes(self):
        key='com.inochi2d.inochi-session.bindings';ext={key:b'[{"bindingType":"RatioBinding","param":5,"axis":0}]','com.inochi2d.inochi-session.animations':b'[]','vendor.extension':bytes(range(256))};a=make({'nodes':{'name':'a'}},ext);b=make({'nodes':{'name':'b'}},ext);self.assertEqual(parse(a)[1:],parse(b)[1:]);self.assertEqual(parse(a)[2],ext)
    def test_ratio_inversion_bounds_and_smoothing(self):
        self.assertEqual(ratio(.25,0,1,-2,2,True),1);self.assertEqual(ratio(5,0,1,-2,2,True),-2);self.assertEqual(ratio(-2,0,1,-2,2,True),2);self.assertEqual(ratio(.25,1,0,0,1),.75);self.assertTrue(0<ratio(1,0,1,0,1,level=5)<1)
    def test_wiring(self):
        def read(n):return (ROOT/n).read_text(encoding='utf8')
        for name,strings in {'Flutter/lib/niji_session607.dart':['com.inochi2d.inochi-session.bindings','com.inochi2d.inochi-session.animations','RatioBinding','sourceName'],'Flutter/lib/niji_live607.dart':['rawStraightRgba','paintPuppetLive607','physics.evaluate','_last','_release'],'Flutter/lib/live_capture.dart':['startGenerated607','_publish(s,frame)','generatedClose?.call()'],'Flutter/lib/main.dart':['add_puppet_live_source607','capture.startGenerated607','onPuppetControl:controlPuppetLive607'],'Core/avs_core/src/lib.rs':['AddPuppetLiveSource607','puppet::validate_new(&model.path)','puppet_model_asset607'],'Flutter/lib/media_source_dock.dart':['2Dモデル実演','puppet607','onPuppetStart!(captureId)']}.items():
            for s in strings:self.assertIn(s,read(name))
    def test_upstream_source_if_supplied(self):
        if UPSTREAM is None:self.skipTest('provide nijiexpose source ZIP')
        with zipfile.ZipFile(UPSTREAM) as z:
            s=z.read('nijiexpose-main/native/src/scene/item.cpp').decode();p=z.read('nijiexpose-main/native/src/tracking/package.cpp').decode();m=z.read('nijiexpose-main/native/port/nijilive/model_io.cpp').decode()
        for token in ('com.inochi2d.inochi-session.bindings','com.inochi2d.inochi-session.animations'):self.assertIn(token,s)
        for token in ('"bindingType"','"sourceType"','"inRange"','"outRange"','"dampenLevel"','outVal=((outRange.y-outRange.x)*inVal)+outRange.x'):self.assertIn(token,p)
        self.assertIn('textureBindings',m)
UPSTREAM=Path(sys.argv.pop(1)) if len(sys.argv)>1 and not sys.argv[1].startswith('-') else None
if __name__=='__main__':unittest.main()
