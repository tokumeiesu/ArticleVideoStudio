"""Independent arithmetic/format and source checks; does not run Flutter."""
import unittest,math,zipfile,sys,json,struct
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
UPSTREAM=sys.argv.pop(1) if len(sys.argv)>1 else None
class Tests(unittest.TestCase):
 def test_affine_roundtrip(self):
  for r in [0,.7,-1.4]:
   a,b,c,d=math.cos(r)*2,math.sin(r)*2,-math.sin(r)*.5,math.cos(r)*.5
   for dx,dy in [(3,-5),(-4,12),(0,0)]:
    scale=7.1;u,v=(a*dx+c*dy)*scale,(b*dx+d*dy)*scale;det=a*d-b*c
    self.assertAlmostEqual((d*u-c*v)/det/scale,dx);self.assertAlmostEqual((-b*u+a*v)/det/scale,dy)
 def test_key_grid_independence_and_binary_tail(self):
  base={'nodes':{'uuid':1,'mesh':{'verts':[-1,-1,1,1]}},'param':[{'bindings':[]}],'vendor':{'untouched':True}}
  tail=b'TEX_SECT'+struct.pack('>I',0)+b'EXT_SECT'+struct.pack('>I',1)+struct.pack('>I',1)+b'x'+struct.pack('>I',3)+b'abc'
  def encode(r):
   j=json.dumps(r).encode();return b'TRNSRTS\0'+struct.pack('>I',len(j))+j+tail
  old=encode(base);b={'node':1,'param_name':'deform','values':[[[[0,0],[0,0]] for _ in range(3)] for _ in range(3)],'isSet':[[False]*3 for _ in range(3)]};base['param'][0]['bindings'].append(b)
  b['values'][1][1][0]=[3,-2];b['isSet'][1][1]=True;b['values'][2][1][1]=[4,5];b['isSet'][2][1]=True
  self.assertEqual(b['values'][1][1],[[3,-2],[0,0]]);self.assertFalse(b['isSet'][0][0]);self.assertEqual(base['nodes']['mesh']['verts'],[-1,-1,1,1]);new=encode(base)
  def payload(data):return data[12+struct.unpack_from('>I',data,8)[0]:]
  self.assertEqual(payload(old),payload(new));self.assertTrue(base['vendor']['untouched'])
 def test_wiring(self):
  lib=ROOT/'Flutter/lib';k=(lib/'puppet_keys609.dart').read_text();m=(lib/'puppet_mesh609.dart').read_text();d=(lib/'puppet_docks.dart').read_text();p=(lib/'puppet_pose606.dart').read_text()
  for token in ['param_name','vertexOffsets','isSet','doc.editRoot','pairs(zero)','validateGrid']:self.assertIn(token,k)
  for token in ['localDelta','onPanEnd','onPanCancel','widget.onMove(i,v)','frozen']:self.assertIn(token,m)
  for token in ['PuppetKey609.nearest','PuppetMesh610','moveGroup610','key.write(doc','Arm / パラメータ編集','s.puppet!.save(','framing:doc']:self.assertIn(token,d)
  self.assertIn('if(t==points[i])return (i,i,0.0)',p)
 def test_original_source(self):
  if not UPSTREAM:self.skipTest('source ZIP required')
  with zipfile.ZipFile(UPSTREAM) as z:
   def read(p):return z.read('nijigenerate-main/'+p).decode()
   for t in ['Set to current','Unset','Reset','incArmedParameter()']:self.assertIn(t,read('source/nijigenerate/panels/parameters.d'))
   self.assertIn('exactly one armed parameter',read('source/nijigenerate/commands/model/set_deform_binding.d'))
   self.assertIn('"param_name":"deform","values":[[[[',read('source/nijigenerate_tests/numeric_serialization.d'))
   self.assertIn('Points',read('source/nijigenerate/viewport/common/mesheditor/tools/enums.d'))
   self.assertIn('編集するキー位置を選ぶ',read('user-doc/tutorial/ja/02-parameter-definition/03-basic-editing-flow.md'))
if __name__=='__main__':unittest.main(verbosity=2)
