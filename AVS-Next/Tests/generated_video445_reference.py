"""Host reference for AVS's bounded preview; Dart widget tests require Flutter SDK."""
import pathlib, struct, unittest, subprocess, shutil
R=pathlib.Path(__file__).resolve().parents[1]
def decode(data):
 u=lambda i:struct.unpack_from('<I',data,i)[0]
 if len(data)<232:raise ValueError('short')
 w,h,fps,n=(u(64),u(68),u(132),u(48));stride=(w*3+3)&~3;p=stride*h;idx=224+n*(8+p)
 if not (1<=w<=512 and 1<=h<=512 and 1<=fps<=30 and 2<=n<=33 and len(data)==idx+8+n*16 and u(4)+8==len(data) and data[0:4]==b'RIFF' and data[112:116]==b'DIB ' and data[idx:idx+4]==b'idx1' and u(184)==0x180001 and u(176)==w and u(idx+4)==n*16):raise ValueError('header')
 result=bytearray()
 for i in range(n):
  off=224+i*(8+p);e=idx+8+i*16
  if data[off:off+4]!=b'00db' or u(off+4)!=p or data[e:e+4]!=b'00db' or u(e+4)!=16 or u(e+8)!=4+i*(8+p) or u(e+12)!=p:raise ValueError('index')
  for y in range(h):
   for x in range(w):
    q=off+8+(h-1-y)*stride+x*3;b,g,r=data[q:q+3];result.extend((r,g,b,255))
 return bytes(result)
class Preview445(unittest.TestCase):
 def test_native_fixture_color(self):
  path=R/'Tests/native_dib444.avi';got=decode(path.read_bytes());self.assertEqual(got,bytes([255,0,0,255,0,255,0,255,0,0,255,255,255,255,255,255,0,0,0,255,255,255,0,255,0,255,255,255,255,0,255,255]))
  if shutil.which('ffmpeg'):self.assertEqual(got,subprocess.check_output(['ffmpeg','-v','error','-i',str(path),'-f','rawvideo','-pix_fmt','rgba','-']))
 def test_corruption(self):
  data=(R/'Tests/native_dib444.avi').read_bytes()
  for i in [0,4,112,176,184,224,228,272,288]:
   bad=bytearray(data);bad[i]^=1
   with self.assertRaises(ValueError):decode(bad)
  with self.assertRaises(ValueError):decode(data[:-1])
 def test_wiring(self):
  read=lambda p:(R/p).read_text(encoding='utf-8')
  s=read('Flutter/lib/generation_docks.dart');self.assertIn('GeneratedVideoPreview445(key:ValueKey(video.promptId)',s);self.assertIn('GeneratedVideoDrag443(video',s);self.assertIn('XFile.fromData(video.bytes',s)
  a=read('Flutter/lib/ai_production.dart');self.assertIn('generatedVideos443.length>=2',a);self.assertIn('[...generatedVideos443,GeneratedVideo443',a)
  p=read('Flutter/lib/generated_video_preview445.dart');self.assertIn('if(decoding||shown==n)return',p);self.assertIn('codec.dispose()',p);self.assertIn('next?.dispose()',p);self.assertIn('if(!mounted)return',p)
if __name__=='__main__':unittest.main()
