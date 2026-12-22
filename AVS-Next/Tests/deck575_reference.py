"""Source integration and independent numeric reference cases; not Dart/Rust execution."""
from pathlib import Path
import unittest,random,math,re
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text()
class Deck575(unittest.TestCase):
 def test_table_edit_render_core_ai(self):
  d=read('Flutter/lib/deck_dock560.dart');r=read('Flutter/lib/deck_diagram564.dart');c=read('Core/avs_core/src/deck560.rs');a=read('Flutter/lib/deck_ai561.dart');i=read('Flutter/lib/deck_import560.dart');e=read('Flutter/lib/deck_export565.dart')
  for key in ['rowWeights575','columnWeights575','borderWidth575','borderColor575']:
   for source in [d,r,c,a,i,e]:self.assertIn(key,source)
  self.assertIn('deckResizeWeights575',d);self.assertIn('xs[x+(m?.cols??1)]',r);self.assertIn('ys[y+(m?.rows??1)]',r);self.assertIn('deckTableEmu575',e);self.assertIn('invalid table dimensions',c)
 def test_dimension_reference(self):
  rng=random.Random(575)
  for _ in range(3000):
   n=rng.randint(1,64);extent=rng.randint(n,12000000);weights=[10**rng.uniform(-2,4) for _ in range(n)];total=sum(weights);edges=[0];acc=0
   for w in weights:
    acc+=w;edges.append(round(acc/total*(extent-n)))
   dims=[1+b-a for a,b in zip(edges,edges[1:])];self.assertEqual(sum(dims),extent);self.assertTrue(all(v>0 for v in dims));self.assertTrue(all(abs(d-1-w/total*(extent-n))<=1.000001 for d,w in zip(dims,weights)))
 def test_stacked_chart_connections(self):
  r=read('Flutter/lib/deck_diagram564.dart');e=read('Flutter/lib/deck_export565.dart');i=read('Flutter/lib/deck_import560.dart');c=read('Core/avs_core/src/deck560.rs');a=read('Flutter/lib/deck_ai561.dart')
  for key in ['stackedColumn','stackedBar']:
   for source in [r,i,c,a]:self.assertIn(key,source)
  for t in ['deckStackRange575(series)','positive[i]','negative[i]','start+v','baseline']:self.assertIn(t,r)
  self.assertIn("${percent?'percentStacked':stacked?'stacked':'clustered'}",e);self.assertIn('${stacked?100:0}',e)
 def test_stacked_reference(self):
  rng=random.Random(1575)
  for _ in range(3000):
   values=[rng.randint(-1000,1000) for _ in range(rng.randint(1,8))];pos=neg=0
   for v in values:
    start=pos if v>=0 else neg;end=start+v
    if v>=0:pos=end;self.assertGreaterEqual(start,0)
    else:neg=end;self.assertLessEqual(start,0)
    self.assertEqual(end-start,v)
   self.assertEqual(pos,sum(max(0,v) for v in values));self.assertEqual(neg,sum(min(0,v) for v in values));self.assertEqual(pos+neg,sum(values))
 def test_outline_and_presets(self):
  c=read('Core/avs_core/src/deck_connector573.rs');e=read('Flutter/lib/deck_export565.dart');i=read('Flutter/lib/deck_import560.dart');self.assertIn('"ellipse"=>a.hypot(b)',c);self.assertIn('"diamond"=>a+b',c);self.assertIn('transform_sites575(v.transform',c);self.assertIn('adjustment!=null?null',e)
  presets=re.search(r'deckPptPreset575\(.*?const \{([^}]+)\}',e).group(1);mapping=dict(re.findall(r"'([^']+)':'([^']+)'",presets));self.assertEqual(len(mapping),44)
  for kind,preset in mapping.items():self.assertIn(f"'{preset}':'{kind}'",i)
  rng=random.Random(2575)
  for _ in range(2500):
   a,b=rng.uniform(.01,3),rng.uniform(.01,3);u,v=rng.uniform(-2,2),rng.uniform(-2,2);x,y=abs(u)/a,abs(v)/b
   for q,norm in [(math.hypot(x,y),math.hypot),(x+y,lambda x,y:x+y)]:self.assertAlmostEqual(norm(x/q,y/q),1,places=10)
if __name__=='__main__':unittest.main(verbosity=2)
