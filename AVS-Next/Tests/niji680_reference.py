"""Upstream format, source integration and independent binary round-trip checks.
Not a Dart/Flutter execution test."""
import json, struct, unittest, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
word=lambda n:struct.pack('>I',n)
KEY='com.inochi2d.inochi-session.bindings'
def section(entries):
    return b'EXT_SECT'+word(len(entries))+b''.join(word(len(k.encode()))+k.encode()+word(len(v))+v for k,v in entries.items())
def decode(data):
    assert data[:8]==b'EXT_SECT';count=struct.unpack_from('>I',data,8)[0];pos=12;result={}
    def take():
        nonlocal pos
        n=struct.unpack_from('>I',data,pos)[0];pos+=4;v=data[pos:pos+n];assert len(v)==n;pos+=n;return v
    for _ in range(count):k=take().decode();result[k]=take()
    assert pos==len(data);return result
class Test(unittest.TestCase):
    def test_binary_reference(self):
        for i in range(256):
            initial={'other.日本語':bytes([i,255-i,0]),KEY:b'[]','animations':b'\x00\xff'}
            before=decode(section(initial));new=json.dumps([{'param':i,'axis':0,'bindingType':'ExpressionBinding','expression':'0.5'}]).encode();before[KEY]=new
            after=decode(section(before));self.assertEqual(after[KEY],new);self.assertEqual({k:v for k,v in after.items() if k!=KEY},{k:v for k,v in initial.items() if k!=KEY})
            self.assertEqual(list(after),list(initial))
    def test_upstream(self):
        with zipfile.ZipFile('/mnt/data/nijiexpose-main.zip') as z:
            p=z.read('nijiexpose-main/native/src/panels/tracking.cpp').decode();item=z.read('nijiexpose-main/native/src/scene/item.cpp').decode()
        for token in ('settingsPopup','Weighted Sum','Weighted Multiply','Ordered','Save to File','Refresh','Dampen','Inverse','valueMap','bindingMap'):self.assertIn(token,p)
        for token in ('saveBindings','bindingKey','param->isVec2','b->axis=i'):self.assertIn(token,item)
    def test_integration(self):
        editor=(ROOT/'Flutter/lib/niji_tracking_editor680.dart').read_text();doc=(ROOT/'Flutter/lib/puppet_document.dart').read_text();live=(ROOT/'Flutter/lib/niji_live607.dart').read_text();dock=(ROOT/'Flutter/lib/puppet_docks.dart').read_text();session=(ROOT/'Flutter/lib/niji_session607.dart').read_text()
        for token in ('Map<Json,String>.identity()','protected[b]==jsonEncode(b)','NijiSession607.supported(b)','validTarget(b)','ObjectKey(item)','replaceTrackingExtension680','Add Event','Add Binding','drivenIds'):self.assertIn(token,editor)
        for token in ('Uint8List.sublistView(tail,0,pos)','...extensions,name:bytes','PuppetDocument.parse(PuppetDocument._'):self.assertIn(token,doc)
        for token in ('editTracking680','await save(current,model,folder,next)','Tracking編集中に対象が変わりました'):self.assertIn(token,dock)
        for token in ('if(restart)stopVmc(notify:false)','session=NijiSession607(candidate);reset()','if(restart)unawaited(startVmc())','identical(previous,session)'):self.assertIn(token,live)
        self.assertIn("if(b['sourceName']=='')return null;",session)
if __name__=='__main__':unittest.main(verbosity=2)
