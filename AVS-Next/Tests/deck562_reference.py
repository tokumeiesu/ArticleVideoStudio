"""Source wiring and independent timeline/polygon/OOXML checks; no Dart/Rust execution."""
import re,unittest,xml.etree.ElementTree as ET
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];LIB=ROOT/'Flutter/lib';CORE=ROOT/'Core/avs_core/src'
def read(p):return p.read_text(encoding='utf8')
def hit(points,x,y):
 inside=False
 for a,b in zip(points,points[-1:]+points[:-1]):
  if (a[1]>y)!=(b[1]>y) and x<(b[0]-a[0])*(y-a[1])/(b[1]-a[1])+a[0]:inside=not inside
 return inside
class Deck562(unittest.TestCase):
 def test_same_polygon_geometry_on_core_and_gui(self):
  rust=read(CORE/'vector.rs');dart=read(LIB/'vector_editor.dart');render=read(LIB/'deck_render560.dart');dock=read(LIB/'deck_dock560.dart')
  for name in ('diamond','pentagon','hexagon','right_arrow','chevron','star5'):
   rk=''.join(p.title() for p in name.split('_'));a=re.search(r'Kind::'+rk+r'=>polygon562\(x,y,&\[(.*?)\]\)',rust)[1];b=re.search(r"'"+name+r"'=>const \[(.*?)\]",dart)[1];a=[tuple(map(float,p)) for p in re.findall(r'\[([\d.]+),([\d.]+)\]',a)];b=[tuple(map(float,p)) for p in re.findall(r'Offset\(([\d.]+),([\d.]+)\)',b)];self.assertEqual(a,b,name);self.assertTrue(hit(a,.5,.5));self.assertTrue(any(not hit(a,x/10,y/10) for x in range(1,10) for y in range(1,10)))
   self.assertIn("'"+name+"'",render)
  self.assertIn('drawVectorArtwork(c,Size(w,h),doc.shapes)',dock);self.assertIn('polygonHit562',dart);self.assertIn('<polygon points="$coords"',dart)
 def test_commands_are_transactional_and_scope_checked(self):
  core=read(CORE/'deck560.rs');engine=read(CORE/'lib.rs');ui=read(LIB/'deck_dock560.dart')
  for op,wire in [('MoveDeckSlide562','move_deck_slide562'),('DuplicateDeckSlide562','duplicate_deck_slide562')]:self.assertIn('Command::'+op,engine);self.assertIn(wire,ui)
  for s in ['slide order requires contiguous slides','slide child extends outside slide','next timeline clip blocks slide duplication','p.time_movable(x)?','scene_pose::remap_parent(&mut n,&remap)','p.range(&d.parent,&d.lane','n.start.checked_add(delta)']:self.assertIn(s,core)
  self.assertIn('expected_revision==self.revision',engine);self.assertIn('self.commit(p)?',engine);self.assertIn('d.data.epoch==projectEpoch(now)',ui);self.assertIn('LongPressDraggable',ui)
 def test_independent_timeline_reorder_duplicate(self):
  slides=[('A',100,500),('B',600,700),('C',1300,300)];order=[slides[1],slides[2],slides[0]];at=100;positions={}
  for name,old,d in order:positions[name]=(at,d,at-old);at+=d
  self.assertEqual(positions,{'B':(100,700,-500),'C':(800,300,-500),'A':(1100,500,1000)})
  copy_at=positions['B'][0]+positions['B'][1];shift=positions['B'][1];self.assertEqual((copy_at,positions['C'][0]+shift,positions['A'][0]+shift,at+shift),(800,1500,1800,2300));self.assertEqual(640+positions['B'][2],140) # relative child clock remains 40
 def test_rich_range_guard_and_render(self):
  rich=read(LIB/'deck_rich562.dart');ui=read(LIB/'deck_dock560.dart');render=read(LIB/'deck_render560.dart');core=read(CORE/'deck560.rs');ai=read(LIB/'deck_ai561.dart')
  for k in ['deckFormatRange562','deckReplaceText562','deckWholeFormat562','buildTextSpan','0xdc00','0xd800','withComposing']:self.assertIn(k,rich)
  self.assertIn('validate_runs562(recipe)?',core);self.assertIn('ch.len_utf16()',core);self.assertIn('boundaries.contains(&b)',core);self.assertIn('deckRichSpan562',render);self.assertIn('onRichChanged:(patch)=>queueRecipe',ui);self.assertIn('pendingRecipe={...?pendingRecipe,...recipe}',ui);self.assertIn('deckReplaceText562(recipe,patch',ai)
  offsets=[0];text='A😀B';
  for c in text:offsets.append(offsets[-1]+len(c.encode('utf-16-le'))//2)
  self.assertEqual(offsets,[0,1,3,4]);self.assertNotIn(2,offsets)
 def test_ooxml_mixed_run_fixture(self):
  s=read(LIB/'deck_import560.dart');self.assertIn('deckReadRich562(tx,scale)',s);self.assertIn('deckChildren(run,\'rPr\')',s);self.assertIn('style(def)',s);self.assertIn('offset+value.length',s)
  src=ET.fromstring('<txBody><p><r><rPr b="1"/><t>A😀</t></r><r><rPr i="1"/><t>B</t></r></p><p><r><t>C</t></r></p></txBody>');out='';runs=[]
  for i,p in enumerate(src.findall('p')):
   if i:out+='\n'
   for r in p.findall('r'):
    value=r.findtext('t');a=len(out.encode('utf-16-le'))//2;out+=value;b=len(out.encode('utf-16-le'))//2;pr=r.find('rPr');
    if pr is not None:runs.append((a,b,pr.attrib))
  self.assertEqual(out,'A😀B\nC');self.assertEqual(runs,[(0,3,{'b':'1'}),(3,4,{'i':'1'})])
 def test_no_separate_ai_chat(self):
  dock=read(LIB/'ai_docks.dart');self.assertEqual(dock.count('TextField(controller:instruction,'),1);self.assertIn('a.editDeck561(latest.jobs',dock);self.assertIn('deckWholeFormat562',read(LIB/'deck_ai561.dart'))
if __name__=='__main__':unittest.main(verbosity=2)
