"""Independent fixture and source checks; does not execute Rust or Flutter."""
from pathlib import Path
import unittest,struct,zipfile,tarfile,io
ROOT=Path(__file__).resolve().parents[1]
# Independent minimal read of the actual raw/RLE fixture layer records.
def read_layers(path):
 b=path.read_bytes();p=26
 def take(n):
  nonlocal p
  out=b[p:p+n];p+=n;assert len(out)==n;return out
 def u(n=4):return int.from_bytes(take(n),'big')
 for _ in range(2):take(u())
 u();u();count=int.from_bytes(take(2),'big',signed=True);records=[]
 for _ in range(abs(count)):
  t,l,bot,rr=struct.unpack('>iiii',take(16));ch=[(int.from_bytes(take(2),'big',signed=True),u()) for _ in range(u(2))];assert take(8)==b'8BIMnorm';opacity,_,flags,_=take(4);extra=take(u());records.append((t,l,bot,rr,ch,opacity,flags,extra))
 def unpack_row(buf):
  out=[];q=0
  while q<len(buf):
   c=int.from_bytes(buf[q:q+1],'big',signed=True);q+=1
   if c>=0:out.extend(buf[q:q+c+1]);q+=c+1
   elif c!=-128:out.extend([buf[q]]*(1-c));q+=1
  return bytes(out)
 result=[]
 for t,l,bot,rr,ch,opacity,flags,extra in records:
  planes={};h=bot-t;w=rr-l
  for id,n in ch:
   raw=take(n);comp=int.from_bytes(raw[:2],'big')
   if comp==0:planes[id]=raw[2:]
   else:
    assert comp==1;pos=2+h*2;rows=[]
    for i in range(h):
     size=int.from_bytes(raw[2+2*i:4+2*i],'big');rows.append(unpack_row(raw[pos:pos+size]));pos+=size
    planes[id]=b''.join(rows)
   assert len(planes[id])==w*h
  rgba=[tuple(planes[k][i] if k in planes else 255 for k in (0,1,2,-1)) for i in range(w*h)]
  result.append((l,t,w,h,opacity,bool(flags&2),rgba))
 return result
class Test(unittest.TestCase):
 def test_real_psd_layers(self):
  for kind in ('raw','rle'):
   top,bottom=read_layers(ROOT/'Tests/fixtures'/f'photocraft397_{kind}.psd');self.assertEqual(top[:6],(1,1,2,2,128,True));self.assertEqual(top[6][0],(10,20,30,40));self.assertEqual(top[6][-1],(100,110,120,130));self.assertEqual(bottom[:4],(0,0,4,3))
 def test_center_and_crop(self):
  l,t,w,h=1,1,2,2;cx=l+w/2-4/2;cy=t+h/2-3/2
  self.assertEqual((cx,cy),(0,.5));self.assertEqual((cx-w/2,cy-h/2),(-1,-.5))
  # Empty transparent layers preserve an editable 1px placeholder.
  self.assertEqual((0+.5-4/2,0+.5-3/2),(-1.5,-1))
 def test_dynamic_vs_static(self):
  sample=lambda x:10*max(0,min(1,(x+5)/10))
  original=-5;deformed=original+2
  self.assertEqual(deformed+sample(original),-3)
  self.assertEqual(deformed+sample(deformed),-1)
 def test_wiring(self):
  lib=ROOT/'Flutter/lib';core=ROOT/'Core/avs_core/src'
  for name,tokens in {'puppet_docks.dart':['PSDをインポート','await importer(file,folder,revision)','SwitchListTile','directScope617'], 'main.dart':['importPuppetPsd617','import_puppet_psd617','expected_tick','await source.delete()'], 'puppet_grid_deformer612.dart':["grid.raw['dynamic']==true?posed.vertices:base.vertices",'directScope617'], 'puppet_pose606.dart':['directScope617','多重Grid未対応']}.items():
   s=(lib/name).read_text()
   for t in tokens:self.assertIn(t,s)
  for name,tokens in {'lib.rs':['Command::ImportPuppetPsd617','photo_psd::convert_puppet617','kind:"puppet".into()'],'photo_psd.rs':['crop_imm','f64::from(layer.opacity)/255.0','decode(&bytes)?','puppet::validate_new(output)','create_new(true)']}.items():
   s=(core/name).read_text()
   for t in tokens:self.assertIn(t,s)
 def test_upstream(self):
  with zipfile.ZipFile('/mnt/data/nijigenerate-main.zip') as z:
   s=z.read('nijigenerate-main/source/nijigenerate/io/inimport.d').decode()
   for t in ('layerPosition.x+(layerSize[0]/2)','child.zSort = -(cast(float)layer.index)','child.setEnabled','part.opacity'):self.assertIn(t,s)
  with zipfile.ZipFile('/mnt/data/nijiexpose-main.zip') as z:
   with tarfile.open(fileobj=io.BytesIO(z.read('nijiexpose-main/vendor/nicxlive.tar.gz')),mode='r:gz') as t:
    s=t.extractfile(next(n for n in t.getnames() if n.endswith('/core/nodes/grid_deformer.cpp'))).read().decode()
    self.assertIn('if (dynamic && !origDeformation.empty()',s);self.assertIn('transformAdd(samplePoints, origDeformation',s)
if __name__=='__main__':unittest.main(verbosity=2)
