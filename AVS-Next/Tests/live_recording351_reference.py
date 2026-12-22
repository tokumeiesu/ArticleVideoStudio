"""Host contract and real FFmpeg mux beyond previous 10s limit; not Dart execution."""
import json,pathlib,random,socket,subprocess,tempfile,threading,unittest,struct
from live_recording350_reference import command,boxes,FF,FP
ROOT=pathlib.Path(__file__).resolve().parents[1]
class ContinuousRecording(unittest.TestCase):
 def test_stop_boundary(self):
  r=random.Random(351)
  for _ in range(10000):
   elapsed=r.randrange(0,48*3600*1000000);fps=r.choice([24,25,30,50,60]);end=(elapsed+250000)//1000000+1
   self.assertGreater(end*1000000-elapsed,250000);self.assertLessEqual(end*1000000-elapsed,1250000)
   audio=end*48000;video=end*fps;blocks,tail=divmod(audio,1024)
   self.assertEqual(blocks*1024+tail,audio);self.assertEqual(audio*fps,video*48000)
   self.assertLess(elapsed*48000//1000000+1024,audio)
 @unittest.skipUnless(FF and FP,'FFmpeg unavailable')
 def test_beyond_ten_seconds(self):
  for hevc in (True,False):
   with self.subTest(hevc=hevc),tempfile.TemporaryDirectory() as td:
    out=pathlib.Path(td)/'continuous.mp4';w,h=160,90;seconds=12;errors=[]
    with socket.create_server(('127.0.0.1',0)) as vs,socket.create_server(('127.0.0.1',0)) as aus,open(pathlib.Path(td)/'stderr','w+b') as log:
     vs.settimeout(8);aus.settimeout(8);p=subprocess.Popen(command(vs.getsockname()[1],aus.getsockname()[1],out,hevc,w,h),stdout=subprocess.DEVNULL,stderr=log)
     try:
      with vs.accept()[0] as v:
       v.settimeout(12);frame=bytes([42,75,135,255])*(w*h);v.sendall(frame)
       with aus.accept()[0] as a:
        a.settimeout(12)
        def audio():
         try:
          remaining=seconds*48000
          while remaining:
           n=min(1024,remaining);a.sendall(struct.pack('<ff',.1,-.1)*n);remaining-=n
          a.shutdown(socket.SHUT_WR)
         except Exception as e:errors.append(e)
        t=threading.Thread(target=audio);t.start()
        try:
         for _ in range(1,seconds*30):v.sendall(frame)
         v.shutdown(socket.SHUT_WR)
        finally:t.join(timeout=20)
        self.assertFalse(t.is_alive());self.assertFalse(errors)
      self.assertEqual(p.wait(timeout=30),0)
     finally:
      if p.poll() is None:p.kill();p.wait(timeout=5)
      if p.returncode:log.seek(0);print(log.read().decode(errors='replace')[-2000:])
    v,a=json.loads(subprocess.check_output([FP,'-v','error','-show_streams','-of','json',str(out)],timeout=10))['streams']
    self.assertEqual(v['nb_frames'],str(seconds*30));self.assertLessEqual(abs(float(v['duration'])-seconds),1/30);self.assertAlmostEqual(float(a['duration']),seconds,places=1)
    self.assertEqual(v['codec_name'],'hevc' if hevc else 'av1');self.assertNotIn(b'moof',boxes(out));self.assertIn(b'moov',boxes(out))
    subprocess.run([FF,'-v','error','-xerror','-i',str(out),'-f','null','-'],check=True,timeout=20)
 def test_wiring(self):
  def read(n):return (ROOT/'Flutter/lib'/n).read_text()
  r,o,m,d,a=map(read,['live_recording.dart','live_output.dart','main.dart','media_source_dock.dart','audio_preview.dart'])
  for term in ['seconds:null,stop:stop','pcm.open(audioSnapshot,rate,repeat:true)','onAudioEnd:','await fillTo(stats.audioFrames~/48000*fps)','await verifyFinalHybrid(destination)']:self.assertIn(term,r)
  self.assertIn('final boundary=(clock.elapsedMicroseconds+250000)~/1000000+1',o);self.assertIn('if(onAudioEnd!=null)await onAudioEnd()',o)
  self.assertIn('await _producer.open(project,0,duration,true)',a);self.assertIn('Uint8List.sublistView(bytes,0,expectedFrames*8)',a)
  self.assertIn('if(_recordStop!=null)return [FilledButton.tonalIcon',m);self.assertIn('onRecordStop:stopLiveHybrid',m);self.assertIn('recording?!recordStopping:writable&&!playing',d)
  self.assertNotIn('seconds*fps',r);self.assertNotIn('2～10秒',d)
if __name__=='__main__':unittest.main(verbosity=2)
