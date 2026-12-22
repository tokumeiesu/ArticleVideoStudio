"""Independent numerical and source connection checks; not Dart execution."""
import math,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Test(unittest.TestCase):
 def test_grid_points_row_major(self):
  xs=[-5,0,5];ys=[-10,0,10];offsets=[0]*18;offsets[8:10]=[2,3]
  pts=[(x+offsets[2*i],y+offsets[2*i+1]) for i,(x,y) in enumerate((x,y) for y in ys for x in xs)]
  self.assertEqual(pts[4],(2,3));self.assertEqual(pts[0],(-5,-10));self.assertEqual(pts[-1],(5,10))
 def test_wrap_identity(self):
  a=.3; m=(math.cos(a),math.sin(a),-math.sin(a),math.cos(a),8,2)
  def pos(x,y):return (m[0]*x+m[2]*y+m[4],m[1]*x+m[3]*y+m[5])
  vertices=[pos(x,y) for x,y in [(-5,-10),(-5,10),(5,-10),(5,10)]]
  xs,ys=zip(*vertices);axes=[(min(v),(max(v)+min(v))/2,max(v)) for v in (xs,ys)]
  self.assertTrue(all(axes[0][0]<=x<=axes[0][-1] and axes[1][0]<=y<=axes[1][-1] for x,y in vertices))
 def test_circle(self):
  weight=lambda d,r:max(0,min(1,1-d/r));self.assertEqual([weight(d,40) for d in (0,10,20,40,50)],[1,.75,.5,0,0]);self.assertEqual([weight(d,40)*8 for d in (0,10,40)],[8,6,0])
 def test_wiring(self):
  lib=ROOT/'Flutter/lib';d=(lib/'puppet_docks.dart').read_text();doc=(lib/'puppet_document.dart').read_text();g=(lib/'puppet_grid_edit613.dart').read_text();b=(lib/'puppet_mesh610.dart').read_text();k=(lib/'puppet_key_tools611.dart').read_text()
  for t in ['wrapGrid613','PuppetGridOverlay613','PuppetGridEdit613.move','onBrush:(weights,delta)','weights?[i]??1.0','PuppetKey609.coordinateCount(part)']:self.assertIn(t,d)
  for t in ["'grid_axis_x':ax","'grid_axis_y':ay","'formation':0","'dynamic':false","'children':[child]","canWrapGrid613"]:self.assertIn(t,doc)
  for t in ['key.write(doc,part,values)','onPanEnd','onPanCancel','frame.localDelta','PuppetGridFrame613.world']:self.assertIn(t,g)
  for t in ['circleWeight','brushWeights','widget.onBrush?.call(weights,v)','delta.dx*w']:self.assertIn(t,b)
  self.assertIn('PuppetKey609.coordinateCount(doc.parts[part])',k)
if __name__=='__main__':unittest.main(verbosity=2)
