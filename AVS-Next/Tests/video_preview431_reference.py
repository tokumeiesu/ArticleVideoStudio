"""Real host FFmpeg test + source wiring checks; not a Flutter/Rust runtime proof."""
import pathlib, re, subprocess, tempfile, unittest, time
ROOT=pathlib.Path(__file__).resolve().parents[1]
def run(args):
 return subprocess.run(['ffmpeg','-hide_banner',*args],check=True,capture_output=True,timeout=30)
class VideoPreview(unittest.TestCase):
 def test_one_pass_vfr_and_pcm(self):
  with tempfile.TemporaryDirectory() as d:
   p=pathlib.Path(d);src=str(p/'vfr.mp4');a=str(p/'old.pcm');b=str(p/'new.pcm')
   run(['-v','error','-f','lavfi','-i','testsrc2=s=320x180:r=30:d=2','-f','lavfi','-i','sine=frequency=440:sample_rate=44100:duration=2','-vf',"select='not(eq(mod(n,5),2))'",'-fps_mode','vfr','-c:v','mpeg4','-threads:v','1','-c:a','aac',src])
   common=['-nostdin','-v','info','-xerror','-n','-protocol_whitelist','file','-threads','4','-i',src]
   video=['-map','0:V:0','-an','-sn','-dn','-filter_threads','1','-vf']
   end=['-fps_mode','passthrough','-f','null','-']
   audio=['-map','0:a:0','-vn','-sn','-dn','-af','aresample=48000:async=1:first_pts=0','-ar','48000','-ac','2','-c:a','pcm_s16le','-f','s16le']
   start=time.perf_counter();old=run(common+video+['settb=AVTB,showinfo']+end);run(common+audio+[a]);old_seconds=time.perf_counter()-start
   start=time.perf_counter();new=run(common+video+['settb=AVTB,showinfo=checksum=0']+end+audio+[b]);new_seconds=time.perf_counter()-start
   pattern=rb'\bn:\s*(\d+)\s+pts:\s*(-?\d+)\s+pts_time:.*?\bs:(\d+)x(\d+)\b'
   x=re.findall(pattern,old.stderr);y=re.findall(pattern,new.stderr);self.assertGreater(len(x),30);self.assertEqual(x,y);self.assertEqual(pathlib.Path(a).read_bytes(),pathlib.Path(b).read_bytes());self.assertGreater(pathlib.Path(b).stat().st_size,0)
   print(f'host VFR frames={len(x)} PCM={pathlib.Path(b).stat().st_size} old={old_seconds:.3f}s new={new_seconds:.3f}s')
 def test_wiring(self):
  read=lambda n:(ROOT/n).read_text()
  dart=read('Flutter/lib/gpu_frame.dart');view=read('Flutter/lib/play_view_dock.dart');raster=read('Flutter/lib/raster_preview.dart');gpu=read('Core/avs_core/src/gpu.rs');source=read('Core/avs_core/src/video.rs');export=read('Core/avs_core/src/frame_sequence.rs');imp=read('Flutter/lib/media_direct_import.dart')
  self.assertIn('renderViewport:canvas',view);self.assertIn('widget.renderViewport??viewport',raster);self.assertIn("ValueKey('common-gpu-preview')",raster)
  self.assertIn('final valid=!widget.suspended&&widget.spec!=null&&(_image!=null||_nativeId!=null)',dart);self.assertIn('await _gpuJob(_native.discard)',dart);self.assertIn('if(oldNative!=null)',dart);self.assertIn('_failureCount<3',dart);self.assertIn('_identity(widget.spec)==_identity(spec)',dart);self.assertIn('await WidgetsBinding.instance.endOfFrame',dart)
  self.assertIn("'preview_decode':true",dart);self.assertIn('self.cache.set_preview_side(preview_decode_side440(req))',gpu);self.assertIn('self.lookahead.clear()',gpu);self.assertIn('for key in keys{self.remove(&key);}',gpu);self.assertIn('preview_decode:false',export);self.assertIn('matches!(d.backend(),0|3)',source);self.assertIn('l.paint_path.is_some()',gpu)
  self.assertIn('Some((v.clone(),v.frame_index(time)?))',gpu);self.assertIn('source.independent_decoder()).preview_scaled(self.preview_side)',gpu);self.assertIn('probe_receipt(&receipt,false)',read('Core/avs_core/src/media_source.rs'));self.assertIn('SeekPreview{tick,expected_revision}',read('Core/avs_core/src/lib.rs'));self.assertIn('session!.seekPreview(t)',read('Flutter/lib/main.dart'));self.assertIn('..._state,for(final key in dynamicKeys)',read('Flutter/lib/project_session.dart'));
  self.assertIn('showinfo=checksum=0',imp);self.assertIn("if(has)...['-map','0:a:0'",imp);self.assertNotIn('Process.run(ffmpeg',imp)
 def test_payload_budget(self):
  for w,h in [(1920,1080),(3840,2160),(1080,1920),(640,480),(7680,4320)]:
   side=max(w,h);a,b=(w,h) if side<=960 else ((w*960+side//2)//side,(h*960+side//2)//side)
   self.assertLessEqual(max(a,b),960);self.assertLessEqual(a*b,w*h)
  self.assertEqual(960*540*4/(3840*2160*4),1/16)
if __name__=='__main__':unittest.main()
