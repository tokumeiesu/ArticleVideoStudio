"""Source integration checks and an independent OOXML/timing/geometry oracle.
Not a Flutter analyzer, a Dart execution, or a Rust execution.
"""
import base64,io,re,unittest,zipfile,xml.etree.ElementTree as ET
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
LIB=ROOT/'Flutter/lib'; CORE=ROOT/'Core/avs_core/src'
class Deck560(unittest.TestCase):
 def test_real_fixture_order_and_layout(self):
  source=(ROOT/'Flutter/test/deck560_test.dart').read_text(); encoded=re.search(r"const fixture = '([^']+)';",source)[1]
  with zipfile.ZipFile(io.BytesIO(base64.b64decode(encoded))) as z:
   self.assertIsNone(z.testzip());p=ET.fromstring(z.read('ppt/presentation.xml'));rels=ET.fromstring(z.read('ppt/_rels/presentation.xml.rels'))
   r={v.attrib['Id']:v.attrib['Target'] for v in rels};ids=[v.attrib['{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id'] for v in p.iter() if v.tag.endswith('}sldId')];self.assertEqual([r[x] for x in ids],['slides/slide2.xml','slides/slide1.xml'])
   sl=ET.fromstring(z.read('ppt/'+r[ids[0]]));self.assertEqual(next(v.text for v in sl.iter() if v.tag.endswith('}t')),'Second file first');self.assertEqual(next(v.attrib['advTm'] for v in sl.iter() if v.tag.endswith('}transition')),'2500')
   lo=ET.fromstring(z.read('ppt/slideLayouts/slideLayout1.xml'));off=next(v for v in lo.iter() if v.tag.endswith('}off'));ext=next(v for v in lo.iter() if v.tag.endswith('}ext'));self.assertEqual(int(off.attrib['x'])*1280/12192000,100);self.assertEqual(int(ext.attrib['cx'])*1280/12192000,800)
 def test_registry_and_service(self):
  self.assertIn("'スライドエディター':DockRegistration.module",(LIB/'dock_registry.dart').read_text());self.assertIn('deckPlan560:session!.deckPlan560',(LIB/'main.dart').read_text());self.assertIn("'op':'deck_static_at566'",(LIB/'project_session.dart').read_text());self.assertIn('RasterPreview(visuals:inline==null?plan:plan.where',(LIB/'deck_dock560.dart').read_text())
 def test_core_commands_registered(self):
  s=(CORE/'lib.rs').read_text();rust=(CORE/'deck560.rs').read_text();ui=(LIB/'deck_dock560.dart').read_text()
  for op in ['ImportDeck560','AppendDeckSlide560','AddDeckObject560','UpdateDeckObject560','SetDeckNotes560','SetDeckDuration560']:
   self.assertIn('Command::'+op,s);wire=re.sub(r'(?<!^)(?=[A-Z])','_',op).lower();self.assertIn(wire,ui)
  self.assertIn('p.nodes.push(node(',rust);self.assertIn('p.assets.push(Asset',rust);self.assertIn('p.editable(id)?',rust);self.assertIn('p.range(',rust);self.assertIn('raster::validate_png',rust);self.assertNotIn('struct ProjectDeck',rust)
 def test_no_apply_and_stale_result_guard(self):
  s=(LIB/'deck_dock560.dart').read_text();self.assertIn('onChanged:(v)=>queueRecipe',s);self.assertIn('expected_revision',s);self.assertIn('projectEpoch(s)==expectedEpoch',s);self.assertIn('await WidgetsBinding.instance.endOfFrame',s);self.assertIn('if(!committed&&dir!=null',s);self.assertIn('DragTarget<PoolAssetDrag>',s);self.assertIn('s.commitTransform(id,r,t,worldSpace:true)',s)
 def test_archive_limits_and_relationship_policy(self):
  s=(LIB/'deck_import560.dart').read_text();self.assertIn('crc(result)!=e.$5',s);self.assertIn('TargetMode',s);self.assertIn('External',s);self.assertIn('DTD 非対応',s);self.assertIn('_LimitSink(e.$3)',s);self.assertIn('deckMatchPlaceholder',s)
 def test_independent_canvas_transform_and_duration(self):
  # Existing compositor scales image to contain, then applies the normalized transform.
  for x,y,w,h in [(0,0,1280,720),(320,180,640,360),(20,10,200,600),(100,100,1000,30)]:
   f=min(1280/w,720/h);sx=w/(w*f);sy=h/(h*f);tx=(x+w/2-640)/1280;ty=(y+h/2-360)/720
   self.assertAlmostEqual(640+tx*1280-w*f*sx/2,x);self.assertAlmostEqual(360+ty*720-h*f*sy/2,y)
  slides=[(0,500),(500,700),(1200,100)];new=800;delta=new-slides[0][1];result=[(0,new)]+[(a+delta,b) for a,b in slides[1:]];self.assertEqual(result,[(0,800),(800,700),(1500,100)])
if __name__=='__main__':unittest.main(verbosity=2)
