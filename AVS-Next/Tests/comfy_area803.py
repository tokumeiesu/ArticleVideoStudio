from pathlib import Path
import base64,json,runpy,struct,unittest,zlib
src=Path(__file__).resolve().parents[1]/'Flutter'
rows=json.loads((src/'test/comfy_area803_test.dart').read_text(encoding='utf8').split("const fixtures=r'''")[1].split("'''")[0])
worker=runpy.run_path(str(src/'assets/embedded_python/avs_graph_e11c4c.py'))
def decoded(png):
 data=base64.b64decode(png);i=8;z=[];w=h=0
 while i<len(data):
  n,t=struct.unpack('>I4s',data[i:i+8]);v=data[i+8:i+8+n];i+=n+12
  if t==b'IHDR': w,h=struct.unpack('>II',v[:8])
  if t==b'IDAT': z.append(v)
 raw=zlib.decompress(b''.join(z)); stride=w*3+1
 assert len(raw)==stride*h and all(raw[k]==0 for k in range(0,len(raw),stride))
 return [w,h,b''.join(raw[k+1:k+stride] for k in range(0,len(raw),stride)).hex()]
class Area(unittest.TestCase):
 def test_worker_png(self):
  for f in rows:
   with self.subTest(f=f['name']):
    graph={'a':{'class_type':'AVSLoadImage','inputs':{}},'b':{'class_type':f['type'],'inputs':dict(f['settings'],image=['a',0])},'p':{'class_type':'SaveImage','inputs':{'images':['b',0],'filename_prefix':'area'}}}
    out=worker['resize_rgb_graph448'](graph,{'a':f['image']})
    self.assertEqual(decoded(out[0]['png']),f['expected'])
if __name__=='__main__':unittest.main()
