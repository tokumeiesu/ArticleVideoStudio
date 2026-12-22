"""Source wiring and independent geometry checks; not Flutter/Rust execution."""
from pathlib import Path
import unittest, math, random
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text()
class Deck580(unittest.TestCase):
 def test_endpoint_box_roundtrip(self):
  rng=random.Random(580)
  for _ in range(3000):
   x=rng.uniform(0,1280)*9525;y=rng.uniform(0,720)*9525;l=rng.uniform(64,1000)*9525;a=rng.uniform(-math.pi,math.pi)
   p=(round(x-math.cos(a)*l/2),round(y-math.sin(a)*l/2));q=(round(x+math.cos(a)*l/2),round(y+math.sin(a)*l/2));w=abs(q[0]-p[0]);h=abs(q[1]-p[1]);dx=w*(-1 if q[0]<p[0] else 1);dy=h*(-1 if q[1]<p[1] else 1)
   self.assertLess(abs(math.hypot(dx,dy)-l),2);self.assertLess(abs(math.sin(math.atan2(dy,dx)-a)),3/l)
   self.assertLess(abs(min(p[0],q[0])+w/2-x),1);self.assertLess(abs(min(p[1],q[1])+h/2-y),1)
 def test_native_connector_and_safe_scope(self):
  e=read('Flutter/lib/deck_export565.dart');i=read('Flutter/lib/deck_import560.dart');c=read('Core/avs_core/src/deck560.rs')
  for s in ('<p:cxnSp>','<a:stCxn','<a:endCxn','<a:tailEnd','exportIds[v[\'id\']]=++nextId','shape.adjust??.06','sites:sites'):self.assertIn(s,e)
  for s in ('deckReadConnector580','pptSource580','pptLink580','straightConnector1',"if(type=='cxnSp')"):self.assertIn(s,i)
  for s in ('remove("pptSource580")','remove("pptLink580")','imported.entry(source).and_modify(|v|*v=None)','deck_connector573::set(p,&placement'):self.assertIn(s,c)
  self.assertIn('Some("line_connector"|"arrow_connector"|"elbow_connector")){let n=p.nodes',c)
 def test_fitted_obstacle_bounds(self):
  rng=random.Random(1580)
  for _ in range(3000):
   w,h=rng.randint(1,8192),rng.randint(1,8192);sx,sy=rng.uniform(.05,4),rng.uniform(.05,4);a=rng.uniform(-math.pi,math.pi);fit=min((16/9)/w,1/h);u=w*fit*sx/2;v=h*fit*sy/2;c,s=math.cos(a),math.sin(a)
   corners=[(c*x-s*y,s*x+c*y) for x in [-u,u] for y in [-v,v]]
   self.assertAlmostEqual(max(x for x,y in corners),abs(c)*u+abs(s)*v);self.assertAlmostEqual(max(y for x,y in corners),abs(s)*u+abs(c)*v)
  r=read('Core/avs_core/src/deck_route578.rs');c=read('Core/avs_core/src/deck_connector573.rs');self.assertIn('from_size580',r);self.assertIn('Bounds::from_size580(t,*size)',c);self.assertIn('a.legacy["deck560"]["kind"]=="background"',c);self.assertIn('n.legacy["deckCaption568"]==true',c)
if __name__=='__main__':unittest.main(verbosity=2)
