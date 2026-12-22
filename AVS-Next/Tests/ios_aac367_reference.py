"""Host-only tests. No Apple SDK, AudioConverter, or AVAssetWriter execution."""
import ctypes as C, pathlib, random, subprocess, tempfile, unittest, json
R=pathlib.Path(__file__).resolve().parents[1]; CL=R/'Adapters/Apple/avs_native/ios/Classes'
class DirectAac(unittest.TestCase):
 def test_portable_packet_math(self):
  with tempfile.TemporaryDirectory() as t:
   t=pathlib.Path(t);src=t/'test.c';lib=t/'test.so'
   src.write_text('#include "AvsAac367Packet.h"\nuint32_t take(uint32_t n,uint32_t *c,uint32_t req){return avs367_pcm_take(n,c,req);}\nint valid(int64_t o,uint32_t n,uint32_t w,uint32_t f){return avs367_packet_valid(o,n,w,f);}\nint pts(int64_t p,uint32_t l,int64_t *v){return avs367_packet_pts(p,l,v);}\n')
   subprocess.run(['cc','-std=c11','-Wall','-Wextra','-Werror','-shared','-fPIC','-O2','-I',str(CL),str(src),'-o',str(lib)],check=True)
   d=C.CDLL(str(lib));d.take.argtypes=[C.c_uint32,C.POINTER(C.c_uint32),C.c_uint32];d.take.restype=C.c_uint32;d.valid.argtypes=[C.c_int64,C.c_uint32,C.c_uint32,C.c_uint32];d.pts.argtypes=[C.c_int64,C.c_uint32,C.POINTER(C.c_int64)]
   rng=random.Random(367)
   for _ in range(1000):
    total=rng.randrange(1,48001);cursor=C.c_uint32();consumed=0
    while consumed<total:
     req=rng.randrange(1,3000);count=d.take(total,C.byref(cursor),req);self.assertEqual(count,min(req,total-consumed));consumed+=count;self.assertEqual(cursor.value,consumed)
    self.assertEqual(d.take(total,C.byref(cursor),1024),0)
   for _ in range(10000):
    p=rng.randrange(0,10**10);leading=rng.randrange(0,48001);out=C.c_int64();self.assertEqual(d.pts(p,leading,C.byref(out)),1);self.assertEqual(out.value,p*1024-leading)
    size=rng.randrange(1,65537);offset=rng.randrange(0,65537);written=offset+size;self.assertEqual(d.valid(offset,size,written,1024),1);self.assertEqual(d.valid(offset,size,written-1,1024),0);self.assertEqual(d.valid(offset,size,written,1000),0)
   for p,l in [(-1,0),(2**63-1,0),(0,48001)]:self.assertEqual(d.pts(p,l,C.byref(C.c_int64())),0)
   self.assertEqual(d.valid(-1,1,8,0),0);self.assertEqual(d.valid(0,0,8,0),0)
   mp=t/'aac.m4a';subprocess.run(['ffmpeg','-v','error','-f','lavfi','-i','sine=frequency=440:sample_rate=48000:duration=2','-ac','2','-c:a','aac','-b:a','192k',str(mp)],check=True)
   info=json.loads(subprocess.check_output(['ffprobe','-v','error','-select_streams','a','-show_packets','-show_entries','packet=pts,pos,size','-of','json',str(mp)]));raw=mp.read_bytes();packets=info['packets'];self.assertEqual(len(packets),95)
   leading=-int(packets[0]['pts']);self.assertGreaterEqual(leading,0)
   for index,q in enumerate(packets):
    pos,n=int(q['pos']),int(q['size']);out=C.c_int64();self.assertEqual(d.valid(pos,n,len(raw),1024),1);self.assertEqual(d.valid(pos,n,pos+n-1,0),0);self.assertEqual(d.pts(index,leading,C.byref(out)),1);self.assertEqual(out.value,int(q['pts']))
 def test_wiring(self):
  a=(CL/'AvsAac367.m').read_text();w=(CL/'AvsLiveRecord365.m').read_text();d=(R/'Flutter/lib/platform/ios_live_recording.dart').read_text();r=(R/'Flutter/lib/live_recording.dart').read_text();m=(R/'Flutter/lib/main.dart').read_text();p=(CL.parent/'avs_native.podspec').read_text()
  for x in ['AudioConverterNew','AudioConverterFillComplexBuffer','kAudioConverterCompressionMagicCookie','kAudioConverterPrimeInfo','CMAudioSampleBufferCreateReadyWithPacketDescriptions','noInput367','iteration<128','max>65536','_frames+=in.total','end<_frames','AudioConverterDispose']:self.assertIn(x,a)
  for x in ['sourceFormatHint:s.directAudio.format','[s.directAudio encode:data size:n]','[s.directAudio finish]','s.audioEos=YES','return drain367(s)<0?-1:1','[s.pendingAudio removeObjectAtIndex:0]','[q.directAudio close]']:self.assertIn(x,w)
  for x in [w,d,p]:self.assertIn('avs_apple_live367_open_direct',x)
  self.assertIn('iosDirectAudio=false',m);self.assertIn('iosDirectAudio:iosDirectAudio',m);self.assertIn('IosLiveRecording(directAudio:iosDirectAudio)',r);self.assertIn('drain.elapsedMilliseconds>=3000',d)
if __name__=='__main__':unittest.main(verbosity=2)
