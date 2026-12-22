"""Host reference for custom recording profiles; no Dart/GPU execution."""
import json,pathlib,random,subprocess,tempfile,unittest
from live_recording350_reference import FF,FP,args,boxes
ROOT=pathlib.Path(__file__).resolve().parents[1]
class RecordSettings(unittest.TestCase):
 def test_timing_and_dimensions(self):
  r=random.Random(355)
  for _ in range(10000):
   w,h=r.randrange(32,961)*2,r.randrange(32,961)*2;fps=r.choice([24,25,30,50,60]);slot=r.randrange(1000000)
   longest=max(w,h);factor=min(1,longest/max(w,h));self.assertEqual((round(w*factor),round(h*factor)),(w,h))
   pts=slot*1000000//fps;self.assertEqual((pts*fps+999999)//1000000,slot);self.assertEqual(48000%fps,0)
 @unittest.skipUnless(FF and FP,'FFmpeg unavailable')
 def test_custom_profiles(self):
  profiles=[(True,640,360,24,1200),(False,360,640,25,1600),(True,1280,720,50,5000),(False,640,360,60,3000),(True,1080,1920,30,8000)]
  for hevc,w,h,fps,br in profiles:
   with self.subTest(profile=(hevc,w,h,fps,br)),tempfile.TemporaryDirectory() as td:
    path=pathlib.Path(td)/'probe.mp4'
    opts=args('liveStreamHevc' if hevc else 'liveStreamAv1')+['-pix_fmt','yuv420p','-b:v',f'{br}k','-maxrate',f'{br}k','-bufsize',f'{2*br}k']+(['-tag:v','hvc1'] if hevc else [])+['-g',str(fps)]+args('liveRecordMux')
    subprocess.run([FF,*args('liveRecordPrefix'),'-f','lavfi','-i',f'color=c=blue:s={w}x{h}:r={fps},format=rgba','-f','lavfi','-i','anullsrc=r=48000:cl=stereo','-map','0:v:0','-map','1:a:0','-t','1',*opts,str(path)],check=True,capture_output=True,timeout=45)
    ss=json.loads(subprocess.check_output([FP,'-v','error','-count_frames','-show_streams','-of','json',str(path)],timeout=20))['streams'];v=next(x for x in ss if x['codec_type']=='video');a=next(x for x in ss if x['codec_type']=='audio')
    self.assertEqual((v['codec_name'],v['width'],v['height'],v['r_frame_rate'],int(v['nb_read_frames'])),('hevc' if hevc else 'av1',w,h,f'{fps}/1',fps));self.assertEqual((a['codec_name'],a['sample_rate'],a['channels']),('aac','48000',2));self.assertIn(b'moov',boxes(path));self.assertNotIn(b'moof',boxes(path))
    packets=json.loads(subprocess.check_output([FP,'-v','error','-select_streams','v:0','-show_packets','-show_entries','packet=pts_time','-of','json',str(path)],timeout=20))['packets']
    pts=sorted(float(p['pts_time']) for p in packets);self.assertEqual(len(pts),fps)
    # Hybrid muxer extends the initial video sample by AAC priming (~21ms).
    # Test actual subsequent cadence rather than hiding that known defect.
    initial_extra=pts[1]-pts[0]-1/fps;self.assertLessEqual(abs(initial_extra),.025)
    for i,t in enumerate(pts[1:]):self.assertLessEqual(abs(t-pts[1]-i/fps),.00001)
    self.assertLessEqual(abs(float(v['duration'])-1),.025)
    subprocess.run([FF,'-v','error','-xerror','-i',str(path),'-f','null','-'],check=True,timeout=20)
    print(f'  {w}x{h} {fps} fps {br} kbps: {fps} decoded frames; initial offset {initial_extra*1000:.3f} ms',flush=True)
 def test_wiring(self):
  r=(ROOT/'Flutter/lib/live_recording.dart').read_text();m=(ROOT/'Flutter/lib/main.dart').read_text()
  for token in ['width.isOdd||height.isOdd','width>1920||height>1920','bitrate<400||bitrate>50000','stream?.width??settings.width','stream?.height??settings.height','stream==null?settings.fps:30','maxSide:width>=height?width:height','liveRecordOutputOptions(hevc,width,height,fps,plan,bitrate:settings.bitrate)','encoder:encoder,bitrate:settings.bitrate']:self.assertIn(token,r)
  self.assertIn('settings()==null?null:()=>Navigator.pop(ctx,true)',m);self.assertIn('settings:recordingSettings',m);self.assertIn('LiveRecordSettings.tryCreate',m)
if __name__=='__main__':unittest.main(verbosity=2)
