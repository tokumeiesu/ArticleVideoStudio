"""Source wiring and independent geometry checks (not Dart execution)."""
import unittest,zipfile,sys,math
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
ZIP=sys.argv.pop(1) if len(sys.argv)>1 else None
class Test(unittest.TestCase):
 def test_triangle(self):
  a,b,c=(-5,-10),(-5,10),(5,-10);p=(-2,-3)
  def sub(a,b):return (a[0]-b[0],a[1]-b[1])
  def cross(a,b):return a[0]*b[1]-a[1]*b[0]
  det=cross(sub(b,a),sub(c,a));v=cross(sub(p,a),sub(c,a))/det;w=cross(sub(b,a),sub(p,a))/det;u=1-v-w
  self.assertAlmostEqual(w,.3);self.assertAlmostEqual(v,.35);self.assertGreater(u,0)
  idx=[0,1,4,1,2,4,2,0,4,2,1,3];self.assertEqual([i for k in range(0,len(idx),3) if 4 not in idx[k:k+3] for i in idx[k:k+3]],[2,1,3])
 def test_lasso(self):
  poly=[(0,0),(10,0),(10,3),(3,3),(3,10),(0,10)]
  def inside(p):
   hits=0
   for a,b in zip(poly,poly[1:]+poly[:1]):
    if (a[1]>p[1])!=(b[1]>p[1]) and p[0]<(b[0]-a[0])*(p[1]-a[1])/(b[1]-a[1])+a[0]:hits+=1
   return hits%2==1
  self.assertTrue(inside((1,9)));self.assertFalse(inside((6,6)))
 def test_group_move(self):
  xy=[0,0,2,2,4,4];base=xy[:]
  for i in {0,2}:xy[2*i]+=3;xy[2*i+1]-=1
  self.assertEqual(xy,[3,-1,2,2,7,3]);self.assertEqual(base,[0,0,2,2,4,4])
 def test_wiring(self):
  lib=ROOT/'Flutter/lib';d=(lib/'puppet_docks.dart').read_text();m=(lib/'puppet_mesh610.dart').read_text();t=(lib/'puppet_topology610.dart').read_text();h=(lib/'puppet_hierarchy610.dart').read_text()
  for x in ['PuppetMesh610(key:','onMove:moveGroup610','key.write(doc,part.index,xy)','PuppetTopology610.insert','PuppetTopology610.remove','LongPressDraggable<int>','PuppetHierarchy610.move','s.puppet!.save(']:self.assertIn(x,d)
  for x in ['onPanCancel','widget.onMove(ids,v)','drag.addAll(selected)','PuppetMesh610.contains','isShiftPressed','isControlPressed']:self.assertIn(x,m)
  for x in ['barycentric','doc.extensions.isNotEmpty','remap','m[\'uvs\']','b.any']:self.assertIn(x,t)
  for x in ['while(i!=null)','if(i==source)return false','children.insert(at,node)','node[\'zsort\']=p.z-to.z','せん断']:self.assertIn(x,h)
 def test_upstream(self):
  if not ZIP:self.skipTest('source ZIP required')
  with zipfile.ZipFile(ZIP) as z:
   def read(p):return z.read('nijigenerate-main/source/nijigenerate/'+p).decode()
   self.assertIn('foreach(select; impl.selected)',read('viewport/common/mesheditor/tools/point.d'))
   self.assertIn('pointInPolygon',read('viewport/common/mesheditor/tools/lasso.d'))
   self.assertIn('setNodeReparentDragTarget',read('widgets/output.d'))
   self.assertIn('setNodeReorderDragTarget',read('widgets/output.d'))
   self.assertIn('circular dependency',read('actions/node.d'))
if __name__=='__main__':unittest.main(verbosity=2)
