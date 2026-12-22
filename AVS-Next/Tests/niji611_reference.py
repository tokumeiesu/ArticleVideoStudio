"""Independent geometry/format and integration checks; not Dart execution."""
import unittest,zipfile,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
ZIP=sys.argv.pop(1) if len(sys.argv)>1 else None
class Test(unittest.TestCase):
 def test_grid(self):
  nx,ny=3,4;v=[(-5+10*x/nx,-10+20*y/ny) for x in range(nx+1) for y in range(ny+1)];uv=[(x/nx,y/ny) for x in range(nx+1) for y in range(ny+1)];faces=[]
  for x in range(nx):
   for y in range(ny):
    a=x*(ny+1)+y;b=a+1;c=a+ny+1;d=c+1;faces.extend([(a,b,c),(c,b,d)])
  self.assertEqual(len(v),20);self.assertEqual(len(faces),24);self.assertEqual(uv[-1],(1,1));self.assertEqual(v[-1],(5,10));area=0
  for a,b,c in faces:
   a,b,c=v[a],v[b],v[c];det=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]);self.assertLess(det,0);area-=det/2
  self.assertAlmostEqual(area,200)
 def test_linear_fill(self):
  axis=[0,.25,1];a=(2,4);b=(10,12);t=(axis[1]-axis[0])/(axis[2]-axis[0]);self.assertEqual(tuple(x+(y-x)*t for x,y in zip(a,b)),(4,6))
 def test_nearest(self):
  axis=[0,.5,1];self.assertEqual(min(range(3),key=lambda i:abs(axis[i]-.1)),0);self.assertEqual(min(range(3),key=lambda i:abs(axis[i]-.4)),1)
 def test_wiring(self):
  l=ROOT/'Flutter/lib';d=(l/'puppet_docks.dart').read_text();m=(l/'puppet_mesh610.dart').read_text();k=(l/'puppet_key_tools611.dart').read_text();g=(l/'puppet_grid611.dart').read_text();p=(l/'puppet_pose606.dart').read_text()
  for token in ['meshBuilder:meshMode','images[part.textureIndex]','PuppetGrid611.create','PuppetKeyTools611.fill','PuppetKeyTools611.invert','PuppetKeyTools611.interpolation']:self.assertIn(token,d)
  for token in ['ui.Vertices','textureCoordinates','p(i)','shader.dispose()','showTexture?widget.texture:null']:self.assertIn(token,m)
  for token in ['if(grid[x][y]!=null)continue','lo<0||hi>=axis.length','dest[\'isSet\'][x][y]=true','doc.editRoot']:self.assertIn(token,k)
  self.assertIn('PuppetTopology610.allowed',g);self.assertIn("mode=='nearest'",(l/'puppet_key_sample685.dart').read_text());self.assertIn('PuppetKeySample685.read',p)
 def test_source(self):
  if not ZIP:self.skipTest('source ZIP required')
  with zipfile.ZipFile(ZIP) as z:
   def read(p):return z.read('nijigenerate-main/source/nijigenerate/'+p).decode()
   self.assertIn('class GridTool',read('viewport/common/mesheditor/tools/grid.d'));self.assertIn('GridDeformer',read('panels/inspector/griddeform.d'));self.assertIn('scaleValueAt(cParamPoint, -1, -1)',read('commands/binding/binding.d'));self.assertIn('InterpolateMode.Nearest',read('panels/parameters.d'))
if __name__=='__main__':unittest.main(verbosity=2)
