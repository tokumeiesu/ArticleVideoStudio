"""Host FFmpeg contract test: actual two-loopback-input mux and software encode.
Not a Dart/GPU/AVS end-to-end runtime test."""
import ast,json,pathlib,re,shutil,socket,subprocess,tempfile,threading,unittest,random,struct
ROOT=pathlib.Path(__file__).resolve().parents[1]
SRC=(ROOT/'Flutter/lib/live_recording.dart').read_text()
FF=shutil.which('ffmpeg');FP=shutil.which('ffprobe')
def args(name):return ast.literal_eval(re.search(r'const '+name+r'=<String>(\[.*?\]);',SRC).group(1))
def command(v,a,out,hevc,w,h):
 return [FF,*args('liveRecordPrefix'),*args('liveRecordVideoInput'),'-video_size',f'{w}x{h}','-framerate','30','-i',f'tcp://127.0.0.1:{v}',*args('liveRecordAudioInput'),'-i',f'tcp://127.0.0.1:{a}','-map','0:v:0','-map','1:a:0',*args('liveRecordHevc' if hevc else 'liveRecordAv1'),'-pix_fmt','yuv420p','-g','30',*args('liveRecordMux'),str(out)]
def boxes(path):
 data=path.read_bytes();kinds=[];i=0
 while i<len(data):
  assert len(data)-i>=8
  n,k=struct.unpack_from('>I4s',data,i);header=8
  if n==1:n=struct.unpack_from('>Q',data,i+8)[0];header=16
  if n==0:n=len(data)-i
  assert header<=n<=len(data)-i
  kinds.append(k);i+=n
 return kinds
class Recording(unittest.TestCase):
 @unittest.skipUnless(FF and FP,'FFmpeg unavailable')
 def test_actual_mux(self):
  for hevc,w,h in [(True,768,432),(False,768,432)]:
   with self.subTest(hevc=hevc),tempfile.TemporaryDirectory() as td:
    path=pathlib.Path(td)/'capture.mp4';errors=[]
    with socket.create_server(('127.0.0.1',0)) as vs,socket.create_server(('127.0.0.1',0)) as aus,open(pathlib.Path(td)/'stderr','w+b') as log:
     vs.settimeout(8);aus.settimeout(8)
     cmd=command(vs.getsockname()[1],aus.getsockname()[1],path,hevc,w,h)
     p=subprocess.Popen(cmd,stdout=subprocess.DEVNULL,stderr=log)
     try:
      v,_=vs.accept()
      with v:
       v.settimeout(8);frame=bytes([180,60,20,255])*(w*h);v.sendall(frame)
       # Verify the real startup contract: exactly one video frame primes the audio input.
       a,_=aus.accept()
       with a:
        a.settimeout(8)
        def feed_audio():
         try:
          for i in range(100):a.sendall(struct.pack('<ff',.125,-.125)*960)
          a.shutdown(socket.SHUT_WR)
         except Exception as e:errors.append(e)
        t=threading.Thread(target=feed_audio);t.start()
        try:
         for i in range(1,60):v.sendall(frame if i%2 else bytes([20,60,180,255])*(w*h))
         v.shutdown(socket.SHUT_WR)
        finally:t.join(timeout=12)
        self.assertFalse(t.is_alive());self.assertFalse(errors)
      self.assertEqual(p.wait(timeout=30),0)
     finally:
      if p.poll() is None:p.kill();p.wait(timeout=5)
      if p.returncode:log.seek(0);print(log.read().decode(errors='replace')[-2500:])
    stream=json.loads(subprocess.check_output([FP,'-v','error','-show_streams','-of','json',str(path)],timeout=10))['streams'];v,a=stream
    self.assertEqual(v['codec_name'],'hevc' if hevc else 'av1');self.assertEqual(v['nb_frames'],'60');self.assertLessEqual(abs(float(v['duration'])-2),1/30)
    self.assertEqual((a['codec_name'],a['sample_rate'],a['channels']),('aac','48000',2));self.assertAlmostEqual(float(a['duration']),2,places=1)
    b=boxes(path);self.assertIn(b'moov',b);self.assertNotIn(b'moof',b)
    subprocess.run([FF,'-v','error','-xerror','-i',str(path),'-map','0:v:0','-map','0:a:0','-f','null','-'],check=True,timeout=20)
 def test_slot_math(self):
  r=random.Random(350)
  for _ in range(10000):
   fps=r.choice([24,25,30,50,60]);n=r.randrange(1,6000);pts=n*1000000//fps
   self.assertEqual((pts*fps+999999)//1000000,n)
   total=300;slots=sorted(r.sample(range(1,total),r.randrange(1,total)));next_slot=1;written=[0]
   for slot in slots:
    written.extend(range(next_slot,slot));written.append(slot);next_slot=slot+1
   written.extend(range(next_slot,total));self.assertEqual(written,list(range(total)))
 def test_wiring(self):
  main=(ROOT/'Flutter/lib/main.dart').read_text();dock=(ROOT/'Flutter/lib/media_source_dock.dart').read_text()
  for s in ['InternetAddress.loopbackIPv4','await accept(vs);await write(v,initial)','await accept(aus)','await fillTo(slot)','await fillTo(stats.audioFrames~/48000*fps)','target-nextSlot>fps','await verifyFinalHybrid(destination)','p.kill()','await pcm.close()','gpu.close()']:
   self.assertIn(s,SRC)
  self.assertIn('-n',args('liveRecordPrefix'));self.assertIn('+hybrid_fragmented+frag_keyframe',args('liveRecordMux'));self.assertNotIn('destination.delete',SRC)
  self.assertIn('onRecord:liveRecordingSupported?recordLiveHybrid:null',main);self.assertIn('Hybrid MP4 録画（試験版）',dock);self.assertIn('await transport.stopAndDrain()',main)
if __name__=='__main__':unittest.main(verbosity=2)
