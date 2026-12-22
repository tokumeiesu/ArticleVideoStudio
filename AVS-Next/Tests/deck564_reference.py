"""Source and independent geometry/reference checks; not compiler tests."""
from pathlib import Path
import re,unittest,math
ROOT=Path(__file__).resolve().parents[1]
def read(s):return (ROOT/s).read_text(encoding='utf8')
class Deck564(unittest.TestCase):
 def test_gallery_matches_core_and_editor(self):
  dart=read('Flutter/lib/vector_editor.dart');rust=read('Core/avs_core/src/vector.rs');gallery=read('Flutter/lib/deck_shapes564.dart').split('const deckShapeLabels564')[0];renderer=read('Flutter/lib/deck_render560.dart');
  names=re.findall(r"'([a-z][a-z_0-9]+)'",gallery);self.assertEqual(len(names),108);self.assertEqual(len(set(names)),108)
  kinds=re.search(r'const deckShapeKinds562=\[(.*?)\]',renderer)[1];self.assertEqual(set(names),set(re.findall(r"'([^']+)'",kinds)))
  for name in names:
   if name in ['rectangle','ellipse','triangle']:continue
   rk=''.join(p.title() for p in name.split('_'));a=re.search(r'Kind::'+rk+r'=>polygon562\(x,y,&\[(.*?)\]\)',rust)[1];b=re.search(r"'"+name+r"'=>const \[(.*?)\]",dart)[1];a=[tuple(map(float,p)) for p in re.findall(r'\[([\d.]+),([\d.]+)\]',a)];b=[tuple(map(float,p)) for p in re.findall(r'Offset\(([\d.]+),([\d.]+)\)',b)];self.assertEqual(a,b,name);self.assertTrue(3<=len(a)<=64 and all(0<=z<=1 for p in a for z in p),name);self.assertGreater(abs(sum(x*yy-xx*y for (x,y),(xx,yy) in zip(a,a[1:]+a[:1]))),0.001,name)
 def test_adjustment_wired_into_all_vector_paths(self):
  dart=read('Flutter/lib/vector_editor.dart');rust=read('Core/avs_core/src/vector.rs');dock=read('Flutter/lib/deck_dock560.dart');render=read('Flutter/lib/deck_render560.dart');self.assertIn('adjusted564(s.kind,u,v,a)',rust);self.assertIn('0.04..=0.9',rust);self.assertEqual(dart.count('vectorPolygon564(s.kind,s.adjust)'),2);self.assertIn('polygonHit562(Offset(u,v),vectorPolygon564(kind,adjust)!)',dart);self.assertIn("'adjust':recipe['adjust564']",render);self.assertIn("format({'adjust564':v})",dock)
 def test_diagram_and_chart_data_guard(self):
  core=read('Core/avs_core/src/deck560.rs');r=read('Flutter/lib/deck_diagram564.dart');dock=read('Flutter/lib/deck_dock560.dart');render=read('Flutter/lib/deck_render560.dart');self.assertIn('validate_diagram564(recipe)?',core);self.assertIn('pie chart requires non-negative values and positive total',core);self.assertIn('paintDeckChart564(canvas,bounds,recipe)',render);self.assertIn('paintDeckSmartArt564(canvas,bounds,recipe)',render);self.assertIn('deckResizeTable564(draft,r,c)',dock);self.assertIn("onPatch:(patch)=>queueRecipe(object['id'] as String,patch)",dock);self.assertIn('utf8.encode(jsonEncode(next)).length>64*1024',dock);self.assertIn('raw.any((v)=>v is! num||!v.isFinite',r)
 def test_chart_import_preserves_supported_type_and_labels(self):
  s=read('Flutter/lib/deck_import560.dart');self.assertIn("e['labels564']=labels",s);self.assertIn("deckDesc(c,'lineChart')",s);self.assertIn("deckDesc(c,'pieChart')",s);self.assertIn("deckAttr(deckFirst(deckDesc(c,'barDir')),'val')=='bar'",s);self.assertIn('先頭系列・基本グラフ',s)
 def test_no_new_timeline_or_ai_chat(self):
  s=read('Flutter/lib/deck_dock560.dart');self.assertIn("'op':'update_deck_object560'",s);self.assertIn('!current(now,revision,expectedEpoch)',s);self.assertEqual(read('Flutter/lib/ai_docks.dart').count('TextField(controller:instruction,'),1)
 def test_independent_layout_bounds(self):
  for n in range(1,13):
   for i in range(n):
    a=-math.pi/2+2*math.pi*i/n;w=min(.3,1.25/n);h=min(.27,1.15/n);x=.5+.32*math.cos(a);y=.5+.34*math.sin(a);self.assertTrue(0<=x-w/2<=x+w/2<=1 and 0<=y-h/2<=y+h/2<=1)
if __name__=='__main__':unittest.main(verbosity=2)
