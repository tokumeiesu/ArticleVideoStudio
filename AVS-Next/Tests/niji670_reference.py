"""Upstream source/layout and independent matrix arithmetic; not Flutter runtime."""
import pathlib,random,unittest,zipfile,sys,math
ROOT=pathlib.Path(__file__).resolve().parents[1]
UPSTREAM=sys.argv.pop(1) if len(sys.argv)>1 and sys.argv[1].endswith('.zip') else None
class Test(unittest.TestCase):
 def test_upstream(self):
  if not UPSTREAM:self.skipTest('provide nijigenerate ZIP')
  with zipfile.ZipFile(UPSTREAM) as z:
   s=z.read('nijigenerate-main/source/nijigenerate/panels/viewport.d').decode()
   for token in ('"ToolArea", ImGuiDir.Left','"OptionsArea", ImGuiDir.Right','"ConfirmArea", ImGuiDir.Left, ImGuiDir.Down','##Zoom','ResetViewportZoom','ResetViewportPosition','ResetParameters'):self.assertIn(token,s)
 def test_layout_actions(self):
  s=(ROOT/'Flutter/lib/puppet_docks.dart').read_text();i=s.index("ValueKey('niji-left-tools')");j=s.index("ValueKey('niji-right-options')");k=s.index('NijiViewportControls670(controller:transform',j)
  for token in ('頂点編集 (Points)','Depth / Adjust Vertex Depth','ビュー移動','niji-edit-confirm','transformationController:transform'):self.assertIn(token,s[i:j])
  for token in ('Tool Settings','bakeDepth622','batchDepth623','onSelected:keyAction609'):self.assertIn(token,s[j:k])
  for token in ('Animation Edit','Timeline / Animation','テストモード','pose.clear()','export(doc'):self.assertIn(token,s[k:s.index('final tools=panel',k)])
  self.assertIn('enabled:!depthView620&&!(testing&&timeline642)',s[k:])
 def test_matrix_reference(self):
  rng=random.Random(670)
  for _ in range(1000):
   current=rng.uniform(.2,8);x,y=[rng.uniform(-1e4,1e4) for _ in range(2)];request=rng.uniform(-2,10)
   desired=min(8,max(.2,request));factor=desired/current
   matrix=[[current,0,0,x],[0,current,0,y],[0,0,current,0],[0,0,0,1]]
   for col in range(3):
    for row in range(3):matrix[row][col]*=factor
   self.assertAlmostEqual(matrix[0][0],desired);self.assertAlmostEqual(matrix[1][1],desired)
   self.assertEqual((matrix[0][3],matrix[1][3]),(x,y));matrix[0][3]=matrix[1][3]=0
   self.assertAlmostEqual(matrix[0][0],desired);self.assertEqual((matrix[0][3],matrix[1][3]),(0,0))
  s=(ROOT/'Flutter/lib/puppet_viewport670.dart').read_text()
  for token in ('m.setEntry(row,col,m.entry(row,col)*factor)','m.setEntry(0,3,0);m.setEntry(1,3,0)','ValueListenableBuilder<Matrix4>','onChanged:enabled?','SingleChildScrollView'):self.assertIn(token,s)
if __name__=='__main__':unittest.main(verbosity=2)
