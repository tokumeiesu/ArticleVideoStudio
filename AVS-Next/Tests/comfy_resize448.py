"""Execute production RGB code via mobile/desktop worker entrypoints.
Compare against torch interpolate (CPU); no Flutter/OS product build implied.
"""
import base64,io,json,random,sys,unittest
from pathlib import Path
from PIL import Image
import torch
from torch.nn.functional import interpolate
R=Path(__file__).resolve().parents[1];sys.path.insert(0,str(R/'Flutter/assets/embedded_python'))
sys.path.insert(0,str(R/'Flutter/assets/embedded_python/Packaging-E11c-25.0.zip'))
import avs_graph_e11c4c as g, mobile_builtin as mobile, dependency_setup as desktop

def node(t,**p):return {'class_type':t,'inputs':p}
def graph(method='bilinear',w=4,h=2,crop='disabled'):
    return {'a':node('AVSLoadImage'),'r':node('ImageScale',image=['a',0],upscale_method=method,width=w,height=h,crop=crop),'s':node('SaveImage',images=['r',0],filename_prefix='出力')}
def read(o):
    im=Image.open(io.BytesIO(base64.b64decode(o['png'])));return im.size,im.tobytes()
class Resize448(unittest.TestCase):
 def test_worker_entrypoints(self):
    req={'op':'pixel_graph','workflow':graph(),'images':{'a':{'width':2,'height':1,'rgb_hex':'000000ffffff'}}}
    result=json.loads(mobile.dispatch(json.dumps(req)))
    self.assertTrue(result['ok'],result);d=desktop.execution(req,Path('/not-used'))
    self.assertEqual(result['recipe']['outputs'],d['outputs']);self.assertEqual(read(d['outputs'][0]),((4,2),bytes([0,0,0,64,64,64,191,191,191,255,255,255])*2))
    g0={'a':node('EmptyImage',width=3,height=2,color=0x124578,batch_size=1),'r':node('ImageScaleBy',image=['a',0],upscale_method='nearest-exact',scale_by=2.0),'s':node('SaveImage',images=['r',0],filename_prefix='scale')}
    result=json.loads(mobile.dispatch(json.dumps({'op':'builtin','workflow':g0})));self.assertTrue(result['ok'],result);self.assertEqual(read(result['recipe']['outputs'][0]),((6,4),bytes.fromhex('124578')*24))
 def test_torch_comparison(self):
    rng=random.Random(448);cases=0
    for mode in ('nearest-exact','bilinear'):
      for crop in ('disabled','center'):
       for _ in range(50):
        w,h,nw,nh=[rng.randint(1,19) for _ in range(4)];raw=rng.randbytes(w*h*3);p=graph(mode,nw,nh,crop);x=y=0
        if crop=='center':
         if w/h>nw/nh:x=round((w-w*(nw/nh)/(w/h))/2)
         elif w/h<nw/nh:y=round((h-h*(w/h)/(nw/nh))/2)
        if w-2*x<1 or h-2*y<1:continue
        tensor=torch.tensor(list(raw),dtype=torch.float32).reshape(h,w,3).permute(2,0,1)[None,:,y:h-y,x:w-x]
        kw={'align_corners':False} if mode=='bilinear' else {};want=interpolate(tensor,size=(nh,nw),mode=mode,**kw).permute(0,2,3,1).round().clamp(0,255).to(torch.uint8).flatten().tolist()
        o=g.builtin_pixel_dag(p,{'a':{'width':w,'height':h,'rgb_hex':raw.hex()}})[0];size,got=read(o);self.assertEqual(size,(nw,nh));self.assertLessEqual(max(abs(a-b) for a,b in zip(got,want)),1 if mode=='bilinear' else 0);cases+=1
    print('actual RGB vs torch cases:',cases)
 def test_validation_and_chain(self):
    images={'a':{'width':3,'height':2,'rgb_hex':'123456'*6}}
    p=graph(w=6,h=0);p['by']=node('ImageScaleBy',image=['r',0],upscale_method='nearest-exact',scale_by=.5);p['inv']=node('ImageInvert',image=['by',0]);p['mix']=node('AVSBlendSolidImages',a=['inv',0],b=['a',0],weight=50);p['s']['inputs']['images']=['mix',0]
    self.assertEqual(read(g.builtin_pixel_dag(p,images)[0]),((3,2),bytes([128]*18)))
    for bad in [graph('lanczos'),graph(w=1025),graph(w=1024,h=1024,crop='wrong')]:
      with self.assertRaises(ValueError):g.builtin_pixel_dag(bad,images)
    bad=graph();bad['r']['inputs']['image']=['s',0]
    with self.assertRaises(ValueError):g.builtin_pixel_dag(bad,images)
    bad=graph(w=1024,h=1024);bad['s2']=node('SaveImage',images=['r',0],filename_prefix='two')
    with self.assertRaises(ValueError):g.builtin_pixel_dag(bad,images)
    bad=graph();bad['unreachable']=node('EmptyImage',width=1,height=1,color=0,batch_size=1)
    with self.assertRaises(ValueError):g.builtin_pixel_dag(bad,images)
    bad=graph();bad['r']['inputs']['image']=['a',1]
    with self.assertRaises(ValueError):g.builtin_pixel_dag(bad,images)
if __name__=='__main__':unittest.main()
