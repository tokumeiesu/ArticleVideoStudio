"""Independent WSOLA / AVD layout reference checks (not Rust or Dart execution)."""
import math,struct,tempfile,unittest,random
from pathlib import Path
R=Path(__file__).resolve().parents[1]
class Test442(unittest.TestCase):
 def test_pitch(self):
  hop,search=480,240;length=48000
  for a,b in [(0.5,0.5),(.75,.75),(1.5,1.5),(2,2),(.5,1.5),(2,1)]:
   end=round(length*(a+b)/2);source=[math.sin(2*math.pi*400*i/48000) for i in range(end)];out=[];tail=[0.]*hop
   for t in range(0,length,hop):
    expected=round(t*(a+(b-a)*t/(2*length)));low=expected-search
    inp=[source[i] if 0<=i<end else 0. for i in range(low,low+2*hop+2*search)]
    best=search
    if t:
     def score(c):
      x=tail[::8];y=inp[c:c+hop:8];return sum(v*w for v,w in zip(x,y))/math.sqrt(max(1e-20,sum(v*v for v in x)*sum(w*w for w in y)))-.002*abs(c-search)/search
     best=max((c for c in range(0,2*search+1,4) if 0<=low+c<end),key=score)
    out.extend(tail[k]*(1-k/hop)+inp[best+k]*k/hop if t else inp[best+k] for k in range(hop));tail=inp[best+hop:best+2*hop]
   self.assertEqual(len(out),length);n=sum(out[i-1]<=0<out[i] for i in range(2001,46000));hz=n*48000/43999
   print(f'{a:.2f} -> {b:.2f}: {hz:.2f} Hz')
   self.assertLess(abs(hz-400),30)
 def test_layout(self):
  rng=random.Random(442)
  with tempfile.TemporaryDirectory() as d:
   p=Path(d)/'out.avd';path='日本語.mp4'.encode();header=bytes(range(64));ts=b''.join(struct.pack('<Q',i*33333) for i in range(10000));pcm=rng.randbytes(65540)
   with p.open('w+b') as f:
    f.write(bytes(64));f.write(path)
    for i in range(0,len(ts),65536):f.write(ts[i:i+65536])
    end=f.tell();f.seek(0);f.write(header);f.seek(end);f.write(pcm)
   self.assertEqual(p.read_bytes(),header+path+ts+pcm)
 def test_wiring(self):
  read=lambda p:(R/p).read_text(encoding='utf8')
  wave=read('Core/avs_core/src/wave.rs');core=read('Core/avs_core/src/lib.rs');ui=read('Flutter/lib/main.dart');imp=read('Flutter/lib/media_direct_import.dart')
  for v in ['clip_media430::preserve_pitch(n)','pitch.borrow_mut().sample','gain*v[ch]','Self::lane_samples']:self.assertIn(v,wave)
  self.assertIn('preserve_pitch:Option<bool>',core);self.assertIn('pcm_len as f64/(48000.*4.)',core);self.assertIn("'preserve_pitch':answer.$3",ui)
  self.assertNotIn('direct-times.tmp',imp);self.assertIn('sink.setPositionSync(end)',imp);self.assertIn('count*8',imp)
if __name__=='__main__':unittest.main()
