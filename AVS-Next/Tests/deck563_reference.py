"""Source wiring and independent layout/theme reference checks (not Flutter or Rust execution)."""
from pathlib import Path
import re, unittest
ROOT=Path(__file__).resolve().parents[1]
def read(p):return (ROOT/p).read_text(encoding='utf8')
class Deck563(unittest.TestCase):
 def test_theme_palette_reference(self):
  src=read('Flutter/lib/deck_design563.dart').split('const deckLayouts563')[0];palettes={k:[int(v,16) for v in re.findall('0x[0-9a-f]+',p)] for k,p in re.findall(r"'([A-Za-z]+)':\[([^\]]+)\]",src)}
  self.assertEqual(len(palettes),4)
  for p in palettes.values():
   self.assertEqual(len(p),8);self.assertEqual(len(set(p[2:])),6)
   for shift in [0,1,3]:self.assertEqual(set(p[2+((i+shift)%6)] for i in range(6)),set(p[2:]))
  self.assertEqual(palettes['Harbor'][:3],[0xff0b1f2a,0xffffffff,0xff1b7fa6])
 def test_layout_coordinates(self):
  src=read('Flutter/lib/deck_design563.dart');entries=re.findall(r"text\('[^']+','[^']+',([0-9]+),([0-9]+),([0-9]+),([0-9]+),([0-9]+)",src);self.assertEqual(len(entries),9)
  for x,y,w,h,size in [tuple(map(int,e)) for e in entries]:self.assertTrue(0<=x<x+w<=1280 and 0<=y<y+h<=720 and 6<=size<=180)
 def test_atomic_master_scope(self):
  c=read('Core/avs_core/src/deck560.rs');e=read('Core/avs_core/src/lib.rs');ui=read('Flutter/lib/deck_dock560.dart')
  for k in ['p.editable(deck)?','theme target outside deck','duplicate theme target','update_object(p,&u.id,u.path,u.recipe)?','["master563"]']:self.assertIn(k,c)
  self.assertIn('Command::SetDeckMaster563',e);self.assertIn('self.commit(p)?',e);self.assertIn("'op':'set_deck_master563'",ui);self.assertIn('!current(now,revision,expectedEpoch)',ui);self.assertIn('!committed&&dir!=null',ui)
 def test_layout_keeps_content_and_common_history(self):
  ui=read('Flutter/lib/deck_dock560.dart');fn=ui.split('Future<void> changeLayout563')[1].split('void slideOrder562')[0];self.assertIn("'action':'transform'",fn);self.assertIn("'action':'add'",fn);self.assertIn("'action':'layout563'",fn);self.assertNotIn("'action':'delete'",fn);self.assertIn('deckNewSlide563',ui)
 def test_paragraph_metadata_connections(self):
  r=read('Flutter/lib/deck_rich562.dart');core=read('Core/avs_core/src/deck560.rs');ui=read('Flutter/lib/deck_dock560.dart');render=read('Flutter/lib/deck_render560.dart');imp=read('Flutter/lib/deck_import560.dart')
  for k in ['deckRebaseParagraphs563','deckFormatParagraphs563','deckParagraphSlice563']:self.assertIn(k,r)
  self.assertIn('validate_paragraphs563(recipe)?',core);self.assertIn('paintDeckParagraphs563',render);self.assertIn("'paragraphs563':recipe['paragraphs563']??[]",ui);self.assertIn('DeckPptTheme563',imp);self.assertIn('overrideClrMapping',imp);self.assertIn("'paragraphs563':paragraphs",imp)
 def test_no_new_chat_or_independent_document(self):
  self.assertEqual(read('Flutter/lib/ai_docks.dart').count('TextField(controller:instruction,'),1);self.assertIn('deckReplaceText562(recipe,patch',read('Flutter/lib/deck_ai561.dart'));self.assertIn('deck560',read('Flutter/lib/deck_design563.dart'))
if __name__=='__main__':unittest.main(verbosity=2)
