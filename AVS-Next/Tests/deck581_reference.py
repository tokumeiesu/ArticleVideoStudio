"""Static wiring and independent fitted-image connector geometry, not Core execution."""
from pathlib import Path
import math,random,unittest
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text()
class Deck581(unittest.TestCase):
 def test_fitted_rectangle(self):
  rng=random.Random(581)
  for _ in range(3000):
   w,h=rng.randint(1,8192),rng.randint(1,8192);sx,sy=rng.uniform(.1,4),rng.uniform(.1,4);angle=rng.uniform(-math.pi,math.pi);aspect=16/9;fit=min(aspect/w,1/h);u,v=w*fit*sx/2,h*fit*sy/2
   a,b=rng.uniform(-2,2),rng.uniform(-2,2);c,s=math.cos(angle),math.sin(angle);x,y=c*a+s*b,-s*a+c*b;q=max(abs(x)/u,abs(y)/v)
   self.assertAlmostEqual(max(abs(x/q)/u,abs(y/q)/v),1,places=10)
   nx,ny=sx*w*fit/aspect,sy*h*fit;self.assertAlmostEqual(nx*aspect/2,u);self.assertAlmostEqual(ny/2,v)
 def test_endpoint_connections(self):
  c=read('Core/avs_core/src/deck_connector573.rs');d=read('Flutter/lib/deck_dock560.dart');pane=read('Flutter/lib/deck_connector573.dart');self.assertIn('endpoint581(p,target)',c);self.assertIn('fitted581(t,*images.get(id)?)',c);self.assertIn('image_size581(a,n)?',c);self.assertIn('deckImageEndpoint581(n,a,r)',d)
  for value in ['deckCaption568','subtitle436','background','width','height']:self.assertIn(value,pane);self.assertIn(value,c)
 def test_preset_scope(self):
  e=read('Flutter/lib/deck_export565.dart');i=read('Flutter/lib/deck_import560.dart');a=read('Flutter/lib/deck_ai561.dart')
  for k,p in [('double_wave','doubleWave'),('ribbon2','ribbon2'),('ellipse_ribbon','ellipseRibbon'),('ellipse_ribbon2','ellipseRibbon2'),('vertical_scroll','verticalScroll'),('horizontal_scroll','horizontalScroll')]:self.assertIn(f"'{k}':'{p}'",e);self.assertIn(f"'{p}':'{k}'",i);self.assertIn(k,a)
  for k,p in [('arc','arc'),('circular_arrow','circularArrow')]:self.assertIn(f"'{p}':'{k}'",i);self.assertNotIn(f"'{k}':'{p}'",e)
if __name__=='__main__':unittest.main(verbosity=2)
