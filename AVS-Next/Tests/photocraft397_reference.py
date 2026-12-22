"""Static integration and independent PSD byte fixtures, not Rust/Dart execution."""
from pathlib import Path
import struct, io
ROOT=Path(__file__).resolve().parents[1]
checks={
 'Core/avs_core/src/lib.rs':['mod photo_psd;', 'ImportPhotoPsd{','ExportPhotoPsd{','photo_psd::import(&mut p','photo_psd::export(&self.project','PSD import revision changed'],
 'Core/avs_core/src/photo_psd.rs':['fn packbits','fn decode','fn encode','fn import(','fn export(','layers.reverse()','create_new(true)','photo_effect::require_flat(a)?','PSD layer masks not supported','PSD clipping layers not supported','PSD layer outside canvas','MAX_TOTAL','MAX_FILE','PSD PackBits row overflow','PSD only supports Normal blend layers','offset_layer_fixtures','import_export_undo'],
 'Flutter/lib/main.dart':['importPhotoPsd(file,rev,at)','file.openRead()','if(!registered&&await dir.exists())','import_photo_psd','exportPsd:exportPhotoPsd','session!.exportPhotoPsd','key==LogicalKeyboardKey.keyS'],
 'Flutter/lib/project_session.dart':['Json exportPhotoPsd','return _invoke({\'op\':\'export_photo_psd\''],
 'Flutter/lib/photocraft_chrome.dart':['別名で保存…（PSD）','b.exportPsd'],
 'Flutter/lib/raster_bindings.dart':['this.exportPsd','openDocument,exportPsd,home'],
}
for path,terms in checks.items():
 text=(ROOT/path).read_text(encoding='utf-8')
 for term in terms: assert term in text,(path,term)
print('[PASS]',sum(map(len,checks.values())),'static integration assertions')

def u16(n):return struct.pack('>H',n)
def u32(n):return struct.pack('>I',n)
def block(b):return u32(len(b))+b

def encode_planes(channels,w,h,rle):
 if not rle:return u16(0)+b''.join(channels)
 rows=[]
 for c in channels:
  for y in range(h):
   row=c[y*w:(y+1)*w]
   assert 1<=len(row)<=128
   rows.append(bytes([len(row)-1])+row)
 return u16(1)+b''.join(u16(len(r)) for r in rows)+b''.join(rows)

def fixture(rle):
 w,h=4,3
 # PSD top-to-bottom, cropped hidden top and opaque full-sized bottom.
 specs=[('Top','上層',(1,1,3,3),128,2,[(10,20,30,40),(50,60,70,80),(90,91,92,93),(100,110,120,130)]),('Bottom','背景',(0,0,4,3),255,0,[(0,0,255,255)]*12)]
 records=[];payload=[]
 for ascii_name,unicode_name,(left,top,right,bottom),opacity,flags,pixels in specs:
  ww,hh=right-left,bottom-top
  channels=[encode_planes([bytes(p[c] for p in pixels)],ww,hh,rle) for c in range(4)]
  rec=struct.pack('>iiiiH',top,left,bottom,right,4)+b''.join(struct.pack('>hI',cid,len(c)) for cid,c in zip([0,1,2,-1],channels))+b'8BIMnorm'+bytes([opacity,0,flags,0])
  name=ascii_name.encode();pascal=bytes([len(name)])+name;pascal+=b'\0'*(-len(pascal)%4)
  uni=unicode_name.encode('utf-16-be');extra=u32(0)+u32(0)+pascal+b'8BIMluni'+block(u32(len(uni)//2)+uni)
  records.append(rec+block(extra));payload+=channels
 info=u16(2)+b''.join(records+payload);info+=b'\0'*(-len(info)%2)
 merged=encode_planes([bytes([c])*12 for c in [0,0,255]],w,h,rle)
 return b'8BPS'+u16(1)+bytes(6)+struct.pack('>HIIHH',3,h,w,8,3)+u32(0)+u32(0)+block(block(info)+u32(0))+merged

for rle in (False,True):
 name='photocraft397_'+('rle' if rle else 'raw')+'.psd'
 expected=fixture(rle)
 assert (ROOT/'Tests/fixtures'/name).read_bytes()==expected
 try:
  from PIL import Image
 except ImportError:
  print('[SKIP] Pillow independent PSD reader unavailable');continue
 with Image.open(io.BytesIO(expected)) as im:
  assert im.format=='PSD' and im.size==(4,3)
  assert im.convert('RGB').getpixel((0,0))==(0,0,255)
  assert im.n_frames==2
  assert [layer[0] for layer in im.layers]==['Top','Bottom']
  assert im.layers[0][2]==(1,1,3,3)
 print('[PASS] Pillow independent PSD fixture:',name)
print('[PASS] 2 deterministic binary fixtures (raw/RLE), native tests not run here')
