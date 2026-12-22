"""Exercise the actual custom mixed runner, verified wheel and desktop dispatch."""
import copy,json,random,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
from comfy_custom_mixed450 import fixture,request,g,node,read,desktop,ImageTensorE11c4b,np,torch,MODULE,CODE,nn,nt
import hashlib

class MixedOutputs452(unittest.TestCase):
 def setUp(self):
    self.tmp=tempfile.TemporaryDirectory();self.root=Path(self.tmp.name);self.entries=desktop.lock_entries(fixture(self.root))
 def tearDown(self):self.tmp.cleanup()
 def graph(self,edge):
    raw=random.Random(452).randbytes(edge*edge*3)
    workflow={'a':node('AVSLoadImage'),'r':node('ImageScale',image=['a',0],width=edge,height=edge,crop='disabled',upscale_method='nearest-exact'),'c':node('AVSHalf450',image=['r',0]),'inv':node('ImageInvert',image=['r',0]),'ci':node('ImageInvert',image=['c',0])}
    for k,src in zip(('s1','s2','s3','s4'),('r','c','inv','ci')):workflow[k]=node('SaveImage',images=[src,0],filename_prefix='出力 '+k)
    return dict(op='custom_plan',module=MODULE,workflow=workflow,images={'a':dict(width=edge,height=edge,rgb_hex=raw.hex())},mixed_edge451=edge),raw
 def execute(self,q,m,b):return g.execute_custom(dict(q,op='custom_execute',approved=True),self.root,self.entries,tensor=ImageTensorE11c4b(m,b))
 def test_four_outputs_legacy_and_hd(self):
    for edge in (128,512):
      q,raw=self.graph(edge);results=[]
      for m,b in ((np,'numpy'),(torch,'torch')):
        plan=g.execute_custom(q,self.root,self.entries,plan_versions={b:m.__version__});self.assertEqual(plan['mixed_save_ids452'],['s1','s2','s3','s4']);self.assertFalse(plan['executed'])
        result=self.execute(q,m,b);self.assertEqual(result['mixed_save_ids452'],['s1','s2','s3','s4']);self.assertEqual([o['node'] for o in result['outputs']],plan['mixed_save_ids452']);self.assertEqual(result['mixed_output_pixels452'],4*edge**2)
        pixels=[read(o) for o in result['outputs']];self.assertTrue(all(size==(edge,edge) for size,_ in pixels));self.assertEqual(pixels[0][1],raw);self.assertEqual(pixels[2][1],bytes(255-x for x in raw));self.assertLess(len(json.dumps(result).encode()),5242880)
        if edge==512:self.assertGreater(len(json.dumps(result).encode()),2000000)
        results.append(pixels)
      self.assertEqual(*results)
 def test_validation_preimport(self):
    lock=fixture(self.root,'raise RuntimeError("must not import")\n');self.entries=desktop.lock_entries(lock)
    q,_=self.graph(128)
    for change in ('fifth','zero','disconnected','terminal','legacy'):
      bad=copy.deepcopy(q);w=bad['workflow']
      if change=='fifth':w['s5']=node('SaveImage',images=['r',0],filename_prefix='extra')
      elif change=='zero':
        for k in ('s1','s2','s3','s4'):w.pop(k)
      elif change=='disconnected':w['unused']=node('EmptyImage',width=1,height=1,batch_size=1,color=0)
      elif change=='terminal':w['ci']['inputs']['image']=['s1',0]
      else:
        bad.pop('images');bad.pop('mixed_edge451');w['a']=node('EmptyImage',width=1,height=1,batch_size=1,color=0);w.pop('r');w['c']['inputs']['image']=['a',0];w['inv']['inputs']['image']=['a',0];w['s1']['inputs']['images']=['a',0]
      with self.subTest(change=change),self.assertRaises(ValueError):g.execute_custom(bad,self.root,self.entries,plan_versions={'numpy':np.__version__})
      with self.subTest(change=change),self.assertRaises(ValueError):self.execute(bad,np,'numpy')
 def test_dispatch_and_approval(self):
    base=self.root/'runtime';desc={'version':np.__version__,'sha256':'a'*64};tdesc={'packages':[{'name':'torch','version':torch.__version__}]}
    for b,m,d in [('numpy',np,desc),('torch',torch,tdesc)]:
      key=d['sha256'] if b=='numpy' else hashlib.sha256(json.dumps(d,sort_keys=True,separators=(',',':')).encode()).hexdigest()
      cache=base/(b+'-wheel-cache-v1')/key;cache.mkdir(parents=True);lock=fixture(cache)
      q,_=self.graph(128);q.update(op=b+'_custom_plan',descriptor=d)
      def check(fn):
        p=fn(q,base);self.assertEqual(p['mixed_save_ids452'],['s1','s2','s3','s4']);self.assertFalse(p['executed']);r=dict(q,op=b+'_custom_execute',approved=True,lock=lock)
        with self.assertRaises(ValueError):fn(dict(r,approved=False),base)
        with self.assertRaises(ValueError):fn(dict(r,lock={}),base)
        self.assertEqual(fn(r,base)['mixed_output_pixels452'],4*128**2)
      if b=='numpy':
        with patch.object(nn,'record',return_value=d),patch.object(nn,'cached',return_value=b'fixture'),patch.object(nn,'run_numpy',side_effect=lambda *a,custom=None,**kw:custom(m)):check(desktop.numpy_custom)
      else:
        with patch.object(nt,'record',return_value=d),patch.object(nt,'execute',side_effect=lambda *a,custom=None,**kw:custom(m)):check(desktop.torch_custom)
 def test_gui_wiring(self):
    r=Path(__file__).resolve().parents[1]/'Flutter/lib';a=(r/'ai_production.dart').read_text();d=(r/'generation_docks.dart').read_text()
    self.assertIn("result['mixed_save_ids452']",a);self.assertIn("result['mixed_output_pixels452']!=totalPixels",a);self.assertIn('actual.toSet().length!=expected.length',a);self.assertIn('item.image.candidate.title',d)
if __name__=='__main__':unittest.main(verbosity=2)
