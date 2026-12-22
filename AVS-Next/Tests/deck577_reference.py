"""Source wiring and independent numerical reference; not a Flutter/Rust run."""
from pathlib import Path
import math,random,unittest
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text()
class Deck577(unittest.TestCase):
 def test_scatter_routes(self):
  for path in ['Flutter/lib/deck_diagram564.dart','Flutter/lib/deck_dock560.dart','Flutter/lib/deck_import560.dart','Flutter/lib/deck_ai561.dart','Core/avs_core/src/deck560.rs']:
   self.assertIn('scatterX577',read(path))
  d=read('Flutter/lib/deck_diagram564.dart');self.assertIn('paintDeckScatter577(c,bounds,r);return;',d);self.assertIn('(x[i]-xr.$1)/(xr.$2-xr.$1)',d)
  e=read('Flutter/lib/deck_export565.dart');self.assertIn('deckScatterXml577(r)',e);self.assertIn('<c:xVal>',e);self.assertIn('<c:yVal>',e);self.assertIn('[(100,200,\'b\'),(200,100,\'l\')]',e);self.assertIn('<v>${xs[i]}</v>',e)
  i=read('Flutter/lib/deck_import560.dart');self.assertIn('xx[j]!=x[j]',i);self.assertIn("deckReadScatter577(c,e,warnings,name)",i)
 def test_ranges_reference(self):
  rng=random.Random(577)
  for _ in range(3000):
   values=[rng.uniform(-1e100,1e100) for _ in range(rng.randint(1,64))];values=values if rng.random()>.3 else [values[0]]*len(values)
   lo,hi=min(values),max(values)
   if lo==hi:pad=max(1,abs(lo)*.05);lo-=pad;hi+=pad
   self.assertGreater(hi,lo);self.assertTrue(all(0<=(v-lo)/(hi-lo)<=1 for v in values))
 def test_triangle_boundary_reference(self):
  rng=random.Random(1577)
  for _ in range(2000):
   u,v=rng.uniform(-2,2),rng.uniform(-2,2);q=max(abs(u),abs(v));a,b=u/q,v/q;lo,hi=0.,1.
   for _ in range(32):
    m=(lo+hi)/2;x,y=.5+a*m*.5,.5+b*m*.5
    if 0<=x<=1 and 0<=y<=1 and abs(x-.5)<=y*.5:lo=m
    else:hi=m
   x,y=.5+a*lo*.5,.5+b*lo*.5;self.assertTrue(abs(x-.5)<=y*.5+1e-12);self.assertLess(min(abs(1-y),abs(abs(x-.5)-y*.5)),1e-8)
  self.assertIn('vector::convex_ray577(kind,u/w,v/h)',read('Core/avs_core/src/deck_connector573.rs'))
  self.assertIn('contains(k,0.5+u*mid*0.5,0.5+v*mid*0.5)',read('Core/avs_core/src/vector.rs'))
 def test_callout_catalog(self):
  for k in ['down_arrow_callout','up_arrow_callout','left_arrow_callout','right_arrow_callout','flowchart_manual_input_reverse']:
   for path in ['Flutter/lib/deck_render560.dart','Flutter/lib/deck_shapes564.dart','Flutter/lib/vector_editor.dart','Flutter/lib/deck_ai561.dart']:self.assertIn(k,read(path))
if __name__=='__main__':unittest.main(verbosity=2)
