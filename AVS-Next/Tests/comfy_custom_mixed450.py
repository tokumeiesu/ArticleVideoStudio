"""Real CPU tensor and pure-wheel execution, using local fixtures, not a product build."""
import copy, hashlib, io, json, tempfile, unittest, zipfile, sys
from pathlib import Path
from unittest.mock import patch
from comfy_resize448 import g,node,read,desktop
from avs_dependencies_e11c import ImageTensorE11c4b
import native_numpy as nn
import native_torch as nt
import numpy as np
import torch
torch.set_num_threads(2)

MODULE='avsfixture450'
CODE='''
class Half:
    FUNCTION='run'
    RETURN_TYPES=('IMAGE',)
    @classmethod
    def INPUT_TYPES(cls):return {'required':{'image':('IMAGE',)}}
    def run(self,image):
        image *= .5
        return (image,)
class Bad:
    FUNCTION='run'
    RETURN_TYPES=('IMAGE',)
    @classmethod
    def INPUT_TYPES(cls):return {'required':{'image':('IMAGE',)}}
    def run(self,image):return (image*float('nan'),)
NODE_CLASS_MAPPINGS={'AVSHalf450':Half,'AVSBad450':Bad}
'''

def fixture(root,code=CODE):
    buf=io.BytesIO();meta=MODULE+'-1.0.dist-info/'
    with zipfile.ZipFile(buf,'w') as z:
        for name,data in {MODULE+'/__init__.py':code,meta+'METADATA':f'Name: {MODULE}\nVersion: 1.0\n',meta+'WHEEL':'Wheel-Version: 1.0\nRoot-Is-Purelib: true\nTag: py3-none-any\n',meta+'RECORD':''}.items():z.writestr(name,data)
    data=buf.getvalue();sha=hashlib.sha256(data).hexdigest();(root/(sha+'.whl')).write_bytes(data)
    p=dict(name=MODULE,version='1.0',filename=MODULE+'-1.0-py3-none-any.whl',sha256=sha)
    lock=dict(schema=1,target='desktop-py3',packages=[p]);(root/'lock.json').write_text(json.dumps(lock));return lock

def workflow():
    return {'a':node('AVSLoadImage'), 'r':node('ImageScale',image=['a',0],width=4,height=1,crop='disabled',upscale_method='bilinear'), 'c':node('AVSHalf450',image=['r',0]), 'b':node('AVSBlendSolidImages',a=['r',0],b=['c',0],weight=50), 'r2':node('ImageScaleBy',image=['b',0],upscale_method='nearest-exact',scale_by=2), 's':node('SaveImage',images=['r2',0],filename_prefix='混在')}

def request():return dict(op='custom_plan',module=MODULE,workflow=workflow(),images={'a':dict(width=2,height=1,rgb_hex='000000ffffff')})

class Mixed450(unittest.TestCase):
 def setUp(self):
    self.temp=tempfile.TemporaryDirectory();self.root=Path(self.temp.name);self.lock=fixture(self.root);self.entries=desktop.lock_entries(self.lock)
 def tearDown(self):self.temp.cleanup()
 def test_real_wheel_both_backends(self):
    q=request();out=[]
    for module,backend in [(np,'numpy'),(torch,'torch')]:
        plan=g.execute_custom(q,self.root,self.entries,plan_versions={backend:module.__version__})
        self.assertEqual(plan['custom_types'],['AVSHalf450']);self.assertFalse(plan['executed']);self.assertNotIn(MODULE,sys.modules)
        result=g.execute_custom(dict(q,op='custom_execute',approved=True),self.root,self.entries,tensor=ImageTensorE11c4b(module,backend))
        self.assertTrue(result['mixed_image_executed450']);self.assertEqual(result['mixed_image_device450'],'cpu');self.assertTrue(result['mixed_image_selected450']);self.assertNotIn(MODULE,sys.modules)
        size,pixels=read(result['outputs'][0]);self.assertEqual(size,(8,2))
        # Half mutates its argument, but the original r branch must stay intact.
        # Resize preserves .25, .75; legacy blend rounds its two inputs to RGB8.
        row=bytes([0,48,144,192]);expected=b''.join(bytes([v])*6 for v in row)*2
        self.assertEqual(pixels,expected);out.append(pixels)
    self.assertEqual(*out)
 def test_reject_before_import(self):
    lock=fixture(self.root,'raise RuntimeError("must not import")\n');entries=desktop.lock_entries(lock)
    q=request();self.assertFalse(g.execute_custom(q,self.root,entries,plan_versions={'numpy':np.__version__})['executed'])
    for change in ('missing','extra','huge','huge_input','method','port','disconnected','no_tensor','unapproved','tampered'):
        r=copy.deepcopy(q);r.update(op='custom_execute',approved=True);tensor=ImageTensorE11c4b(np,'numpy')
        if change=='missing':r.pop('images')
        elif change=='extra':r['images']['extra']=r['images']['a']
        elif change=='huge':r['workflow']['r']['inputs']['width']=129
        elif change=='huge_input':r['images']['a'].update(width=129,rgb_hex='ffffff'*129)
        elif change=='method':r['workflow']['r']['inputs']['upscale_method']='lanczos'
        elif change=='port':r['workflow']['r']['inputs']['image']=['a',1]
        elif change=='disconnected':r['workflow']['unused']=node('EmptyImage',width=1,height=1,batch_size=1,color=0)
        elif change=='no_tensor':tensor=None
        elif change=='unapproved':r['approved']=False
        else:(self.root/(lock['packages'][0]['sha256']+'.whl')).write_bytes(b'tampered')
        with self.subTest(change=change),self.assertRaises(ValueError):g.execute_custom(r,self.root,entries,tensor=tensor)
 def test_without_selected_image(self):
    q=request();q.pop('images');q['workflow']['a']=node('EmptyImage',width=2,height=1,batch_size=1,color=0xffffff)
    for m,backend in ((np,'numpy'),(torch,'torch')):
        plan=g.execute_custom(q,self.root,self.entries,plan_versions={backend:m.__version__});self.assertFalse(plan['mixed_image_selected450'])
        result=g.execute_custom(dict(q,op='custom_execute',approved=True),self.root,self.entries,tensor=ImageTensorE11c4b(m,backend));self.assertFalse(result['mixed_image_selected450']);self.assertEqual(read(result['outputs'][0]),((8,2),bytes([192])*48))
 def test_runtime_bounds_and_bad_image(self):
    for module,backend in [(np,'numpy'),(torch,'torch')]:
      for error in ('scale','nan','shape'):
        q=request();q.update(op='custom_execute',approved=True)
        if error=='scale':q['workflow']['r']['inputs'].update(width=128);q['workflow']['r2']['inputs']['scale_by']=2
        elif error=='nan':q['workflow']['c']['class_type']='AVSBad450'
        else:q['workflow']['b']['inputs']['b']=['a',0]
        with self.subTest(backend=backend,error=error),self.assertRaises(ValueError):g.execute_custom(q,self.root,self.entries,tensor=ImageTensorE11c4b(module,backend))
 def test_existing_legacy_custom_graph(self):
    q=dict(op='custom_execute',module=MODULE,approved=True,workflow={'a':node('EmptyImage',width=2,height=1,batch_size=1,color=0xffffff),'c':node('AVSHalf450',image=['a',0]),'s':node('SaveImage',images=['c',0],filename_prefix='legacy')})
    for m,backend in ((np,'numpy'),(torch,'torch')):
      result=g.execute_custom(q,self.root,self.entries,tensor=ImageTensorE11c4b(m,backend));self.assertNotIn('mixed_image_executed450',result);self.assertEqual(read(result['outputs'][0]),((2,1),bytes([128])*6))
 def test_dispatch_snapshot_and_approval(self):
    # Use actual dependency_setup snapshot, wheel/lock checking and execute_custom;
    # only the fixed private native runtime bootstrap is substituted by host modules.
    base=self.root/'runtime';desc={'version':np.__version__,'sha256':'a'*64};tdesc={'packages':[{'name':'torch','version':torch.__version__}]}
    for backend,module,descriptor in [('numpy',np,desc),('torch',torch,tdesc)]:
      key=descriptor['sha256'] if backend=='numpy' else hashlib.sha256(json.dumps(descriptor,sort_keys=True,separators=(',',':')).encode()).hexdigest()
      cache=base/(backend+'-wheel-cache-v1')/key;cache.mkdir(parents=True);lock=fixture(cache)
      q=request();q.update(op=backend+'_custom_plan',descriptor=descriptor)
      if backend=='numpy':
        with patch.object(nn,'record',return_value=descriptor),patch.object(nn,'cached',return_value=b'fixture'),patch.object(nn,'run_numpy',side_effect=lambda *a,custom=None,**kw:custom(module)):
          self.check_dispatch(desktop.numpy_custom,q,base,lock)
      else:
        with patch.object(nt,'record',return_value=descriptor),patch.object(nt,'execute',side_effect=lambda *a,custom=None,**kw:custom(module)):
          self.check_dispatch(desktop.torch_custom,q,base,lock)
 def check_dispatch(self,fn,q,base,lock):
    plan=fn(q,base);self.assertFalse(plan['executed']);self.assertEqual(plan['lock'],lock)
    req=dict(q,op=q['op'].replace('_plan','_execute'),lock=lock,approved=True)
    with self.assertRaises(ValueError):fn(dict(req,approved=False),base)
    with self.assertRaises(ValueError):fn(dict(req,lock={}),base)
    self.assertTrue(fn(req,base)['mixed_image_executed450'])
 def test_gui_wiring(self):
    root=Path(__file__).resolve().parents[1]/'Flutter/lib'
    docks=(root/'generation_docks.dart').read_text();env=(root/'environment_embedded_python.dart').read_text();ai=(root/'ai_production.dart').read_text()
    self.assertIn('inputEdge450=mixed450?selectedMixedEdge451:selectedRgbSize',docks);self.assertIn('module:module,images:images',docks)
    self.assertIn("'op':'numpy_custom_plan','descriptor':descriptor,'workflow':graph,'module':module,if(images!=null)'images':images",env)
    self.assertIn("'op':'torch_custom_execute','workflow':graph,'descriptor':lock,'module':module,'lock':wheels,'approved':true,if(images!=null)'images':images",env)
    self.assertIn("result['mixed_image_executed450']!=true",ai)
    canvas=(root/'workflow_canvas435.dart').read_text();self.assertIn('graphOutputs450',canvas);self.assertIn("unknownPort450='未検証'",canvas)

if __name__=='__main__':unittest.main(verbosity=2)
