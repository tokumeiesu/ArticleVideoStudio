"""Host regression for 382: source contracts and reference arithmetic; not target execution."""
from pathlib import Path
import unittest, random, tempfile, subprocess, shutil, json
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text()
class Output382(unittest.TestCase):
 def test_uhd_admission(self):
  valid=lambda w,h: 0<w<=8192 and 0<h<=8192 and w*h<=7680*4320
  for w,h in [(3840,2160),(7680,4320),(4320,7680),(4096,4096)]:
   self.assertTrue(valid(w,h));self.assertLessEqual(w*h*4,128*1024*1024)
  for w,h in [(0,4320),(8192,8192),(8193,1),(7680,4321)]:self.assertFalse(valid(w,h))
  gpu=read('Core/avs_core/src/gpu.rs');seq=read('Core/avs_core/src/frame_sequence.rs');main=read('Flutter/lib/main.dart')
  for x in ['pub fn valid_output_dimensions','<=7680*4320','max_storage_buffer_binding_size','max_texture_dimension_2d','132710400']:self.assertIn(x,gpu)
  for x in ['gpu::valid_output_dimensions','render_private_with_lookahead','native RGBA queue remains limited']:self.assertIn(x,seq)
  self.assertIn('if(eightK())7680',main);self.assertIn('if(!eightK()&&width>3840)',main)
  self.assertIn('if(highResolution&&(!hevc',read('Flutter/lib/media_mp4_export.dart'))
 def test_apple_encoder(self):
  a='Adapters/Apple/avs_native/ios/Classes/'
  rec=read(a+'AvsLiveRecord365.m');enc=read(a+'AvsHevc366.m');dart=read('Flutter/lib/platform/ios_live_recording.dart')
  gpu=rec.split('API365 int32_t avs_apple_live382_gpu_video',1)[1].split('API365 int32_t avs_apple_live365_audio',1)[0]
  for x in ['avs_next_gpu_apple_present','CVPixelBufferGetIOSurface','directVideo382(s,NULL,0,pixel)','gpuLastPixel','avs365_pts_matches','s.frames==0?-2:0']:self.assertIn(x,gpu)
  self.assertIn('VTCompressionSessionGetPixelBufferPool',enc);self.assertIn('kCVPixelBufferPoolAllocationThresholdKey:@3',enc)
  self.assertIn('VTCompressionSessionEncodeFrame(_session,pixel',enc);self.assertIn('VTCompressionSessionCompleteFrames',enc)
  self.assertIn('if(status==-2)return false',dart);self.assertIn('Isolate.run(()=>_gpuVideo382',dart)
  self.assertIn('avs_apple_live382_gpu_video',read('Adapters/Apple/avs_native/ios/avs_native.podspec'))
 def test_android_encoder(self):
  a='Adapters/Android/';cpp=read(a+'AvsGpuPreview381.cpp');kt=read(a+'AvsLiveRecord358.kt')
  for x in ['EGL_RECORDABLE_ANDROID','eglPresentationTimeANDROID','pts*1000','drawEncoder','eglSwapBuffers','if(!encoder&&ANativeWindow_setBuffersGeometry']:self.assertIn(x,cpp)
  for x in ['COLOR_FormatSurface','candidate.createInputSurface()','signalEndOfInputStream()','lastGpuOwner','drawEncoder(owner,surface,w,h,pts)','listOf(true,false)','nextVideo++;pump()']:self.assertIn(x,kt)
  self.assertIn('gpuInput=reply?',read('Flutter/lib/platform/android_live_recording.dart'))
 def test_slot_contract(self):
  rng=random.Random(382)
  for _ in range(1000):
   fps=rng.choice([24,25,30,50,60]);target=fps*rng.randrange(1,5)
   seen=[0];last=0
   for n in range(1,target):
    if rng.randrange(4)==0:continue
    seen.extend([last]*(n-len(seen)));seen.append(n);last=n
   seen.extend([last]*(target-len(seen)))
   self.assertEqual(len(seen),target);self.assertEqual(seen,sorted(seen));self.assertTrue(all(v<=i for i,v in enumerate(seen)))
  live=read('Flutter/lib/live_recording.dart');clock=read('Flutter/lib/live_output.dart')
  self.assertIn('gpuSend(null,LiveOutputClock.pts(nextGpuSlot,fps))',live)
  self.assertIn('nativeVideoAt:(slot)async',live);self.assertIn('if(nativeVideoAt!=null)',clock)
  self.assertIn('await fillGpu(stats.audioFrames~/48000*fps)',live);self.assertIn('verifyFinalHybrid(destination)',live)
 @unittest.skipUnless(shutil.which('ffmpeg') and shutil.which('ffprobe'),'host FFmpeg unavailable')
 def test_host_8k_png(self):
  with tempfile.TemporaryDirectory() as t:
   p=Path(t)/'8k.png'
   subprocess.run(['ffmpeg','-v','error','-f','lavfi','-i','color=c=black:s=7680x4320:r=1','-frames:v','1','-threads','1','-y',str(p)],check=True,timeout=20)
   result=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_entries','stream=width,height','-of','json',str(p)],timeout=10))
   self.assertEqual(result['streams'][0],{'width':7680,'height':4320})
if __name__=='__main__':unittest.main(verbosity=2)
