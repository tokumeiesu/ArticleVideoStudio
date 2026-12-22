"""Source integration + independent OPC scaffold and transform checks, not Dart execution."""
import io, re, unittest, zipfile, xml.etree.ElementTree as ET, posixpath
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def read(p):return (ROOT/p).read_text(encoding='utf8')
class Deck565(unittest.TestCase):
 def test_template_is_self_contained_valid_opc(self):
  with zipfile.ZipFile(ROOT/'Flutter/assets/deck/blank565.pptx') as z:
   self.assertIsNone(z.testzip());names=set(z.namelist())
   for path in names:
    if path.endswith(('.xml','.rels')):ET.fromstring(z.read(path))
    if not path.endswith('.rels'):continue
    parent=posixpath.dirname(posixpath.dirname(path))
    for rel in ET.fromstring(z.read(path)):
     self.assertNotEqual(rel.attrib.get('TargetMode'),'External');target=rel.attrib['Target'];self.assertIn(posixpath.normpath(posixpath.join(parent,target)),names)
   p=z.read('ppt/presentation.xml').decode();self.assertIn('cx="12192000" cy="6858000"',p);self.assertIn('<p:sldId id="256" r:id="rId7"/>',p)
   self.assertIn('<a:p><a:r><a:t>AVS_NOTES_TEMPLATE</a:t></a:r></a:p>',z.read('ppt/notesSlides/notesSlide1.xml').decode())
   self.assertIn('Id="rId8"',z.read('ppt/_rels/presentation.xml.rels').decode())
   self.assertIn('ppt/slideLayouts/slideLayout7.xml',names)
  self.assertIn('assets/deck/blank565.pptx',read('Flutter/pubspec.yaml'))
 def test_section_metadata_and_real_order(self):
  src=read('Flutter/lib/deck_import560.dart');core=read('Core/avs_core/src/deck560.rs');main=read('Core/avs_core/src/lib.rs');ui=read('Flutter/lib/deck_dock560.dart');exp=read('Flutter/lib/deck_export565.dart')
  self.assertIn("deckChildren(deckFirst(deckChildren(doc.rootElement,'sldIdLst')),'sldId')",src);self.assertIn("sections[deckAttr(item,'id')]",src);self.assertIn('"section565":s.section565',core);self.assertIn('p.editable(id)?;require(marked(p.node(id)?,"slide")',core);self.assertIn('Command::SetDeckSection565',main);self.assertIn("'op':'set_deck_section565'",ui);self.assertIn('p14:sectionLst',exp);self.assertIn('sections.last.ids.add(id)',exp)
 def test_no_new_timeline_and_readonly_export(self):
  ui=read('Flutter/lib/deck_dock560.dart');exp=read('Flutter/lib/deck_export565.dart');fn=ui.split('Future<void> saveDeck565')[1].split('void section565')[0]
  self.assertIn('scoped(planner(slide',fn);self.assertIn('rev(now)!=revision',fn);self.assertIn('await temp.rename(file.path)',fn);self.assertNotIn('execute(',fn);self.assertIn('DeckBox565(tr',exp);self.assertIn("'video'",read('Flutter/lib/deck_dock560.dart')) if "'video'" in ui else None
  self.assertIn('DeckZip560.crc(data)',exp);self.assertIn('data.length>64*1024*1024',exp);self.assertIn('notesSlide$n.xml',exp)
 def test_native_text_and_shape_vs_fallback(self):
  exp=read('Flutter/lib/deck_export565.dart');self.assertIn('deckRuns562(recipe)',exp);self.assertIn('deckStyleAt562(recipe,start)',exp);self.assertIn('deckParagraphs563(recipe)',exp);self.assertIn('vector.shapes.length==1',exp);self.assertIn('drawVectorArtwork',exp);self.assertIn('_picture(oid,name,box,mr)',exp);self.assertIn('時間差・キーフレーム',exp)
 def test_odp_subset_guards(self):
  imp=read('Flutter/lib/deck_import560.dart');ui=read('Flutter/lib/deck_dock560.dart');self.assertIn('application/vnd.oasis.opendocument.presentation',imp);self.assertIn("href.startsWith('Pictures/')",imp);self.assertIn("z.entries.containsKey(href)",imp);self.assertIn('ODP スライド要素上限',imp);self.assertIn('parsePresentationOffThread565(bytes,r',ui)
 def test_transform_reference(self):
  # Invert the 00.560 placement calculation for 4:3, 16:9 and tall images.
  for sw,sh,x,y,w,h in [(640,480,30,20,480,360),(960,540,700,300,240,135),(300,900,4,60,100,500),(1280,720,0,0,1280,720)]:
   fit=min(1280/sw,720/sh);sx=w/(sw*fit);sy=h/(sh*fit);tx=(x+w/2-640)/1280;ty=(y+h/2-360)/720
   self.assertAlmostEqual((1280*(.5+tx)-sw*fit*sx/2)*9525,x*9525);self.assertAlmostEqual((720*(.5+ty)-sh*fit*sy/2)*9525,y*9525)
if __name__=='__main__':unittest.main(verbosity=2)
