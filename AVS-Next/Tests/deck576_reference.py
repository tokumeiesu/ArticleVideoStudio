"""Independent numeric checks and source wiring; not Flutter/Rust execution."""
from pathlib import Path
import unittest, random, math
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text()
class Deck576(unittest.TestCase):
 def test_percent_chart_routes(self):
  for name in ['percentColumn','percentBar']:
   for path in ['Flutter/lib/deck_diagram564.dart','Flutter/lib/deck_import560.dart','Flutter/lib/deck_ai561.dart','Core/avs_core/src/deck560.rs']:
    self.assertIn(name,read(path))
  d=read('Flutter/lib/deck_diagram564.dart');e=read('Flutter/lib/deck_export565.dart');i=read('Flutter/lib/deck_import560.dart')
  self.assertIn('s.values[i].abs()',d);self.assertIn('sums[i]==0?0.0',d);self.assertIn('percent?deckPercentSeries576(raw):raw',d);self.assertIn('percentStacked',e);self.assertIn('formatCode="0%"',e);self.assertIn('grouping==\'percentStacked\'',i);self.assertIn('s.values)}</c:val>',e)
 def test_percentage_reference(self):
  rng=random.Random(576)
  for _ in range(3000):
   v=[rng.choice([0,rng.uniform(-1e100,1e100)]) for _ in range(rng.randint(1,8))];total=sum(map(abs,v));p=[x/total if total else 0 for x in v]
   self.assertAlmostEqual(sum(map(abs,p)),1 if total else 0);self.assertTrue(all(math.isfinite(x) and -1<=x<=1 for x in p));self.assertTrue(all(a*b>=0 for a,b in zip(v,p)))
 def test_drag_boundary_reference(self):
  rng=random.Random(1576)
  for _ in range(3000):
   original=[rng.choice([.01,10000,rng.uniform(.01,10000)]) for _ in range(rng.randint(2,64))];i=rng.randrange(1,len(original));pair=original[i-1]+original[i];total=sum(original);f=rng.uniform(-1,1)
   a=max(max(.01,pair-10000),min(min(10000,pair-.01),original[i-1]+f*total));b=max(.01,min(10000,pair-a));new=original[:];new[i-1:i+1]=[a,b]
   self.assertTrue(all(.01<=x<=10000 for x in new));self.assertAlmostEqual(sum(new),total,places=8);self.assertEqual(new[:i-1],original[:i-1]);self.assertEqual(new[i+1:],original[i+1:])
 def test_drag_uses_shared_commit(self):
  d=read('Flutter/lib/deck_dock560.dart');h=read('Flutter/lib/deck_table_handles576.dart');self.assertIn('DeckTableHandles576',d);self.assertIn('updateRecipe(object[',d);self.assertIn('PreviewGeometry',h);self.assertIn('startRevision==widget.revision&&startEpoch==widget.epoch',h);self.assertIn('onPanCancel:()=>setState(clear)',h);self.assertIn('out[boundary-1]=a',h);self.assertIn('out[boundary]=(pair-a)',h);self.assertIn('onPanEnd:',h)
if __name__=='__main__':unittest.main(verbosity=2)
