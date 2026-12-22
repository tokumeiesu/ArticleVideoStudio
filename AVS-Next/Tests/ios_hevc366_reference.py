"""Host test of packet validation against actual HEVC and wiring. No Apple SDK."""
import ctypes as C, pathlib, random, subprocess, tempfile, unittest,json,re
R=pathlib.Path(__file__).resolve().parents[1]; CL=R/'Adapters/Apple/avs_native/ios/Classes'
class DirectHevc(unittest.TestCase):
 def test_packet_validator(self):
  with tempfile.TemporaryDirectory() as t:
   t=pathlib.Path(t); src=t/'test.c';lib=t/'test.so'
   src.write_text('#include "AvsHevc366Packet.h"\nsize_t validate(const uint8_t *p,size_t n,unsigned l){return avs366_hevc_packet(p,n,l);}\n')
   subprocess.run(['cc','-Wall','-Wextra','-Werror','-shared','-fPIC','-O2','-I',str(CL),str(src),'-o',str(lib)],check=True)
   d=C.CDLL(str(lib));f=d.validate;f.argtypes=[C.c_char_p,C.c_size_t,C.c_uint];f.restype=C.c_size_t
   rng=random.Random(366)
   for _ in range(1000):
    k=rng.choice([1,2,4]);nals=[bytes([rng.randrange(0,32)*2,1])+rng.randbytes(rng.randrange(1,64)) for _ in range(rng.randrange(1,8))];p=b''.join(len(n).to_bytes(k,'big')+n for n in nals)
    self.assertEqual(f(p,len(p),k),len(nals));self.assertEqual(f(p,len(p)-1,k),0)
    self.assertEqual(f(p,len(p),3),0)
   for p in [b'\0\0\0\0',b'\0\0\0\1\x02',b'\0\0\0\2\x82\x01',b'\0\0\0\2\x02\x00',b'\0\0\0\2\x40\x01']:
    self.assertEqual(f(p,len(p),4),0)
   mp=t/'test.mp4';subprocess.run(['ffmpeg','-v','error','-f','lavfi','-i','testsrc2=size=160x96:rate=30','-frames:v','60','-c:v','libx265','-x265-params','pools=1:frame-threads=1:bframes=0:log-level=error','-tag:v','hvc1',str(mp)],check=True)
   info=json.loads(subprocess.check_output(['ffprobe','-v','error','-select_streams','v','-show_packets','-show_entries','packet=pos,size','-of','json',str(mp)]));raw=mp.read_bytes();self.assertEqual(len(info['packets']),60)
   for q in info['packets']:
    pos,n=int(q['pos']),int(q['size']);p=raw[pos:pos+n];self.assertGreater(f(p,len(p),4),0);self.assertEqual(f(p,len(p)-1,4),0)
 def test_direct_wiring(self):
  n=(CL/'AvsHevc366.m').read_text();w=(CL/'AvsLiveRecord365.m').read_text();d=(R/'Flutter/lib/platform/ios_live_recording.dart').read_text();r=(R/'Flutter/lib/live_recording.dart').read_text();m=(R/'Flutter/lib/main.dart').read_text();pod=(CL.parent/'avs_native.podspec').read_text();builder=(R/'Tools/adapter_support.py').read_text()
  for s in ['VTCompressionSessionCreate','VTCompressionSessionEncodeFrame','VTCompressionSessionCompleteFrames','VTCompressionSessionInvalidate','kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder','kVTCompressionPropertyKey_UsingHardwareAcceleratedVideoEncoder','if(!hardware)return nil','avs366_hevc_packet','kVTCompressionPropertyKey_AllowFrameReordering:@NO','CMVideoFormatDescriptionGetHEVCParameterSetAtIndex','CMBlockBufferCopyDataBytes','@synchronized(_callbackGate)']:self.assertIn(s,n)
  for s in ['outputSettings:nil sourceFormatHint:fmt','[s.direct encode:data size:n index:s.frames]','CFEqual((__bridge CFTypeRef)s.directFormat,fmt)','[s.video appendSampleBuffer:sample]','[s.direct close]']:self.assertIn(s,w)
  for text in [w,d,pod]:self.assertIn('avs_apple_live366_open_direct',text)
  self.assertIn("('366','367')",builder)
  self.assertIn("'VideoToolbox'",pod);self.assertIn('if(primed){await native.video(initial,0)',r);self.assertIn('if(primed&&slot==0)return',r);self.assertIn('VideoToolbox ハードウェアのみ（試験版）',m)
if __name__=='__main__':unittest.main(verbosity=2)
