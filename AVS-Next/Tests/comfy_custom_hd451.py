"""Production mixed CPU runner with opt-in 512px, using actual host tensors/wheel."""
import copy, tempfile, unittest
from pathlib import Path
from comfy_custom_mixed450 import fixture, request, g, node, read, desktop, ImageTensorE11c4b, np, torch, MODULE, CODE

class MixedHD451(unittest.TestCase):
 def setUp(self):
    self.tmp=tempfile.TemporaryDirectory();self.root=Path(self.tmp.name);self.entries=desktop.lock_entries(fixture(self.root,CODE+'''
class Huge:
    FUNCTION='run'
    RETURN_TYPES=('IMAGE',)
    @classmethod
    def INPUT_TYPES(cls):return {'required':{'image':('IMAGE',)}}
    def run(self,image):
        return (image[:,:1,:1,:].repeat(1,513,1,1) if type(image).__module__.startswith('torch') else __import__('numpy').repeat(image[:,:1,:1,:],513,axis=1),)
NODE_CLASS_MAPPINGS['AVSHuge451']=Huge
'''))
 def tearDown(self):self.tmp.cleanup()
 def run_graph(self,q,m,backend):return g.execute_custom(dict(q,op='custom_execute',approved=True),self.root,self.entries,tensor=ImageTensorE11c4b(m,backend))
 def test_high_resolution_and_legacy(self):
    q=request();q['mixed_edge451']=512;q['images']['a']={'width':256,'height':256,'rgb_hex':'ffffff'*(256*256)};q['workflow']['r']['inputs'].update(width=256,height=256)
    for m,backend in ((np,'numpy'),(torch,'torch')):
      plan=g.execute_custom(q,self.root,self.entries,plan_versions={backend:m.__version__});self.assertEqual(plan['mixed_edge451'],512);self.assertFalse(plan['executed'])
      out=self.run_graph(q,m,backend);self.assertEqual(out['mixed_edge451'],512);self.assertEqual(out['mixed_work_pixels451'],4*256**2+2*512**2+256**2);self.assertEqual(read(out['outputs'][0]),((512,512),bytes([192])*(512*512*3)))
      legacy=copy.deepcopy(q);legacy.pop('mixed_edge451');
      with self.assertRaises(ValueError):self.run_graph(legacy,m,backend)
 def test_invalid_limits_and_dynamic_outputs(self):
    for m,backend in ((np,'numpy'),(torch,'torch')):
      for edge in (True,512.0,513,1024,0):
        with self.assertRaisesRegex(ValueError,'invalid mixed IMAGE edge'):self.run_graph(dict(request(),mixed_edge451=edge),m,backend)
      q=dict(request(),mixed_edge451=512);q['workflow']['c']['class_type']='AVSHuge451'
      with self.assertRaisesRegex(ValueError,'shape'):self.run_graph(q,m,backend)
      q=dict(request(),mixed_edge451=512);q['workflow']['r']['inputs'].update(width=512,height=512);q['workflow']['r2']['inputs']['scale_by']=2
      with self.assertRaisesRegex(ValueError,'width'):self.run_graph(q,m,backend)
      q=dict(request(),mixed_edge451=512);q['workflow']['r']['inputs']['width']=513
      with self.assertRaisesRegex(ValueError,'width'):g.execute_custom(q,self.root,self.entries,plan_versions={backend:m.__version__})
 def test_work_budget(self):
    graph={'a':node('EmptyImage',width=512,height=512,batch_size=1,color=0xffffff),'r':node('ImageScale',image=['a',0],width=512,height=512,crop='disabled',upscale_method='bilinear')}
    last='r'
    for i in range(9):
      k=f'c{i}';graph[k]=node('AVSHalf450',image=[last,0]);last=k
    graph['s']=node('SaveImage',images=[last,0],filename_prefix='budget')
    q=dict(op='custom_plan',module=MODULE,workflow=graph,mixed_edge451=512)
    for m,backend in ((np,'numpy'),(torch,'torch')):
      with self.assertRaisesRegex(ValueError,'work pixel budget'):self.run_graph(q,m,backend)
      smaller=copy.deepcopy(q);smaller['workflow']['a']['inputs'].update(width=128,height=128);smaller['workflow']['r']['inputs'].update(width=128,height=128)
      self.assertTrue(self.run_graph(smaller,m,backend)['executed'])
 def test_gui_contract(self):
    r=Path(__file__).resolve().parents[1]/'Flutter/lib';d=(r/'generation_docks.dart').read_text();e=(r/'environment_embedded_python.dart').read_text();a=(r/'ai_production.dart').read_text()
    self.assertIn('int mixedEdge451=128',d);self.assertIn('mixedEdge451!=selectedMixedEdge451',d);self.assertEqual(e.count("if(mixedEdge451!=128)'mixed_edge451':mixedEdge451"),4);self.assertIn("result['mixed_edge451']!=mixedEdge451",a)
if __name__=='__main__':unittest.main(verbosity=2)
