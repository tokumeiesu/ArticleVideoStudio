"""Static wiring and independent mathematical oracle, not Dart/Rust execution."""
from pathlib import Path
import math,random,unittest,re
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text()
class Deck579(unittest.TestCase):
 def test_combo_shared_axis_wiring(self):
  d=read('Flutter/lib/deck_diagram564.dart');e=read('Flutter/lib/deck_export565.dart');i=read('Flutter/lib/deck_import560.dart');a=read('Flutter/lib/deck_ai561.dart');c=read('Core/avs_core/src/deck560.rs')
  self.assertIn("type=='combo'&&j>0",d);self.assertIn("deckComboXml579(r)",e);self.assertIn("<c:axId val=\"100\"/><c:axId val=\"200\"/></c:lineChart>",e);self.assertIn('deckIsCombo579(c)',i);self.assertIn('ba[0]==la[0]&&ba[1]==la[1]',i);self.assertIn('chartType564=combo',a);self.assertIn('"scatter"|"combo"',c)
 def test_trend_reference(self):
  rng=random.Random(579)
  for _ in range(3000):
   n=rng.randrange(2,65);x=[rng.random() for _ in range(n)];lo,hi=min(x),max(x);x=[(v-lo)/(hi-lo) for v in x];slope=rng.uniform(-2,2);intercept=rng.uniform(-1,1);y=[intercept+slope*v for v in x]
   mx=sum(x)/n;my=sum(y)/n;xx=sum((v-mx)**2 for v in x);xy=sum((v-mx)*(w-my) for v,w in zip(x,y));fit=xy/xx;offset=my-fit*mx
   self.assertAlmostEqual(fit,slope,places=10);self.assertAlmostEqual(offset,intercept,places=10);self.assertAlmostEqual(offset+fit,intercept+slope,places=10)
  d=read('Flutter/lib/deck_diagram564.dart');self.assertIn('if(xx==0)return null',d);self.assertIn('deckLinearTrend579(x.map',d);self.assertIn('c.clipRect(plot.inflate(1))',d)
 def test_trendline_storage_routes(self):
  for p in ['Flutter/lib/deck_ai561.dart','Flutter/lib/deck_dock560.dart','Flutter/lib/deck_diagram564.dart','Flutter/lib/deck_import560.dart','Core/avs_core/src/deck560.rs']:self.assertIn('trendLinear579',read(p))
  e=read('Flutter/lib/deck_export565.dart');self.assertIn('deckTrendEnabled579(r)&&xs.length>1&&xs.any((x)=>x!=xs.first)',e);self.assertIn('<c:trendlineType val="linear"/>',e)
 def test_new_shapes_wired(self):
  for k in ['bent_up_arrow','uturn_arrow','curved_right_arrow','curved_left_arrow','curved_up_arrow','curved_down_arrow','left_right_arrow_callout','up_down_arrow_callout','quad_arrow_callout','pie_wedge','chord','block_arc','cloud']:
   for p in ['Flutter/lib/deck_shapes564.dart','Flutter/lib/deck_render560.dart','Flutter/lib/vector_editor.dart','Flutter/lib/deck_ai561.dart']:self.assertIn(k,read(p))
if __name__=='__main__':unittest.main(verbosity=2)
