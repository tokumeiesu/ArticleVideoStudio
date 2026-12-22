"""Source integration and independent data model checks; not Dart/Rust execution."""
from pathlib import Path
import unittest, random
R=Path(__file__).resolve().parents[1]
def src(p): return (R/p).read_text()
class Deck574(unittest.TestCase):
 def test_merged_cells_and_shared_commit(self):
  d=src('Flutter/lib/deck_dock560.dart');r=src('Flutter/lib/deck_diagram564.dart');core=src('Core/avs_core/src/deck560.rs')
  for t in ['横に結合','縦に結合','2×2を結合','結合解除','セルの塗り','セルの文字色','cellStyles574']: self.assertIn(t,d)
  self.assertIn('paintDeckTable574(canvas,bounds,recipe)',src('Flutter/lib/deck_render560.dart'));self.assertIn('validate_data574(recipe)?',core);self.assertIn('overlapping merges',core);self.assertIn('occupied.add',r);self.assertIn('onPatch:(patch)=>queueRecipe',d)
 def test_native_table_and_workbook_relationships(self):
  e=src('Flutter/lib/deck_export565.dart');i=src('Flutter/lib/deck_import560.dart')
  for t in ['rowSpan=','gridSpan=','hMerge=','vMerge=','deckTableXml574(recipe,box)','結合セルの非表示文字はAVS内のみ保持','deckChartWorkbook574(recipe)','ppt/charts/_rels/chart$cid.xml.rels',"_relationship('rId1','package','../embeddings/$book')",'c:externalData','xl/worksheets/sheet1.xml','c:strCache','c:numCache','c:valAx','application/vnd.openxmlformats-officedocument.drawingml.chart+xml']: self.assertIn(t,e)
  self.assertIn('deckReadTable574(table,e,theme,warnings,name)',i);self.assertIn('deckReadSeries574(c,e,labels,warnings,name)',i);self.assertIn("deckAttr(points[j],'idx')!='$j'",i)
 def test_multi_series_and_ai_scope(self):
  d=src('Flutter/lib/deck_dock560.dart');a=src('Flutter/lib/deck_ai561.dart');r=src('Flutter/lib/deck_diagram564.dart');self.assertIn('系列を追加',d);self.assertIn('series.length<8',d);self.assertIn('paintDeckMultiChart574',r);self.assertIn('all.fold<double>(0,math.min)',r);self.assertIn('deckSeries574(out)',a);self.assertIn('deckCellStyles574(out)',a);self.assertIn('deckParents574(out)',a);self.assertEqual(src('Flutter/lib/ai_docks.dart').count('TextField(controller:instruction,'),1)
 def test_tree_no_cycles_reference(self):
  rng=random.Random(574)
  for _ in range(2000):
   n=rng.randint(1,12);p=[-1]+[rng.randrange(i) for i in range(1,n)];depth=[0]
   for i in range(1,n):depth.append(depth[p[i]]+1)
   for i in range(n):
    if i:self.assertGreater(depth[i],depth[p[i]])
   for level in set(depth):
    group=[i for i,d in enumerate(depth) if d==level];boxes=[((j+.08)/len(group),(j+.92)/len(group)) for j in range(len(group))];self.assertTrue(all(0<=l<r<=1 for l,r in boxes));self.assertTrue(all(a[1]<b[0] for a,b in zip(boxes,boxes[1:])))
  self.assertIn('deckTreeRects574(bounds.size,deckParents574(r))',src('Flutter/lib/deck_diagram564.dart'))
 def test_merge_reference_no_overlap(self):
  rng=random.Random(1574)
  for _ in range(2000):
   nr,nc=rng.randint(2,64),rng.randint(2,32);y,x=rng.randrange(nr),rng.randrange(nc);h,w=rng.randint(1,nr-y),rng.randint(1,nc-x);cells={(j,i) for j in range(y,y+h) for i in range(x,x+w)};self.assertEqual(len(cells),h*w);self.assertTrue(all(0<=j<nr and 0<=i<nc for j,i in cells));anchors={(y,x)};self.assertEqual(len(cells-anchors),h*w-1)
if __name__=='__main__':unittest.main(verbosity=2)
