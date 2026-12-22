"""Independent timing/PCM references and source wiring. Not native runtime."""
import random,unittest,pathlib,subprocess,socket,tempfile,threading,struct,math,array
from live_recording350_reference import command,FF,FP
ROOT=pathlib.Path(__file__).resolve().parents[1]
class TimelineOutput(unittest.TestCase):
 def test_rational_timeline(self):
  r=random.Random(353)
  for _ in range(10000):
   rate=r.randint(1,1000000);fps=r.choice([24,25,30,50,60]);start=r.randrange(0,1000000);length=r.randint(1,rate*4);end=start+length
   seconds=(length+rate-1)//rate
   # first slot outside the half-open range, with exact rational arithmetic
   first_out=(length*fps+rate-1)//rate
   self.assertLess(start+(first_out-1)*rate//fps,end)
   self.assertGreaterEqual(start+first_out*rate//fps,end)
   self.assertLessEqual(first_out,seconds*fps)
   self.assertLess(seconds*rate-length,rate)
 def test_pcm_boundary_and_stop(self):
  r=random.Random(353)
  for _ in range(10000):
   rate=r.randint(1,1000000);start=r.randrange(1000000);end=start+r.randint(1,rate*3)
   n=(end*48000+rate-1)//rate-(start*48000+rate-1)//rate
   sec=(end-start+rate-1)//rate;target=sec*48000
   if n==0:continue
   self.assertLessEqual(n,target)
   elapsed=r.randrange(sec*1000000);stop=min(sec,(elapsed+250000)//1000000+1)*48000
   remaining=n;produced=real=0
   while produced<stop:
    requested=min(1024,stop-produced);got=min(1024,remaining);remaining-=got
    real+=min(got,requested);produced+=requested
   self.assertEqual(real,min(n,stop));self.assertEqual(produced,stop)
 @unittest.skipUnless(FF and FP,'FFmpeg unavailable')
 def test_dynamic_mux(self):
  # 1.5 s changing content followed by the finite-output padding to 2 s.
  w,h=160,90
  for hevc in (True,False):
   with self.subTest(hevc=hevc),tempfile.TemporaryDirectory() as td:
    dest=pathlib.Path(td)/'timeline.mp4';errors=[]
    with socket.create_server(('127.0.0.1',0)) as vs,socket.create_server(('127.0.0.1',0)) as aus,open(pathlib.Path(td)/'stderr','w+b') as log:
     vs.settimeout(8);aus.settimeout(8);p=subprocess.Popen(command(vs.getsockname()[1],aus.getsockname()[1],dest,hevc,w,h),stdout=subprocess.DEVNULL,stderr=log)
     try:
      red=bytes([210,30,20,255])*(w*h);green=bytes([20,190,30,255])*(w*h);black=bytes([0,0,0,255])*(w*h)
      with vs.accept()[0] as v:
       v.settimeout(12);v.sendall(red)
       with aus.accept()[0] as a:
        a.settimeout(12)
        def audio():
         try:
          for start in range(0,96000,1024):
           b=bytearray()
           for i in range(start,min(start+1024,96000)):
            sample=(.2 if i<48000 else .1)*math.sin(2*math.pi*440*i/48000) if i<72000 else 0.
            b.extend(struct.pack('<ff',sample,sample))
           a.sendall(b)
          a.shutdown(socket.SHUT_WR)
         except Exception as e:errors.append(e)
        t=threading.Thread(target=audio);t.start()
        try:
         for i in range(1,60):v.sendall(red if i<30 else green if i<45 else black)
         v.shutdown(socket.SHUT_WR)
        finally:t.join(timeout=15)
        self.assertFalse(t.is_alive());self.assertFalse(errors)
      self.assertEqual(p.wait(timeout=30),0)
     finally:
      if p.poll() is None:p.kill();p.wait(timeout=5)
      if p.returncode:log.seek(0);print(log.read().decode(errors='replace')[-1000:])
    rgb=subprocess.check_output([FF,'-v','error','-i',str(dest),'-map','0:v:0','-fps_mode','passthrough','-f','rawvideo','-pix_fmt','rgb24','-'],timeout=15)
    self.assertEqual(len(rgb),60*w*h*3)
    def pixel(i):return rgb[(i*w*h+w*h//2)*3:(i*w*h+w*h//2)*3+3]
    self.assertGreater(pixel(10)[0],150);self.assertLess(pixel(10)[1],70)
    self.assertGreater(pixel(40)[1],130);self.assertLess(pixel(40)[0],70)
    self.assertLess(max(pixel(55)),20)
    raw=subprocess.check_output([FF,'-v','error','-i',str(dest),'-map','0:a:0','-f','f32le','-ac','2','-'],timeout=15)
    samples=array.array('f');samples.frombytes(raw)
    def rms(start,end):
     data=samples[int(start*48000)*2:int(end*48000)*2];return math.sqrt(sum(x*x for x in data)/len(data))
    self.assertGreater(rms(.3,.6),.08);self.assertGreater(rms(1.15,1.35),.03);self.assertLess(rms(1.75,1.9),.002)
 def test_wiring(self):
  def read(p):return (ROOT/p).read_text()
  r=read('Flutter/lib/live_recording.dart');o=read('Flutter/lib/live_output.dart');t=read('Flutter/lib/live_timeline_output.dart');p=read('Flutter/lib/audio_preview.dart');m=read('Flutter/lib/main.dart');c=read('Core/avs_core/src/lib.rs')
  for token in ['timeline.tickAtSlot(slot,fps)','await planner!.read(at)','await pcm.openTimeline(timeline.project,timeline.start,timeline.end,timeline.rate)','maxSeconds:timeline?.seconds','await planner?.close()','else if(hasAudio)await pcm.open(audioSnapshot,rate,repeat:true)']:self.assertIn(token,r)
  self.assertIn('await readVideoAt(index)',o);self.assertIn('math.min(endSecond!,boundary)',o);self.assertIn('seconds??maxSeconds',o)
  self.assertIn('slot*rate~/fps',t);self.assertIn("'op':'composite_at'",t);self.assertIn('Isolate.spawn(_timelinePlanWorker',t)
  self.assertIn('await _producer.open(project,start,end-start,false)',p);self.assertIn('if(n!=required||bytes.length!=n*8)',p);self.assertIn('if(remaining==0)return Uint8List(expectedFrames*8)',p)
  self.assertEqual(m.count('LiveTimelineRange(project,at,transport.timelineEnd,rate)'),2);self.assertEqual(m.count('stop:stop,timeline:timeline'),2)
  self.assertIn('Command::CompositeAt{tick}=>',c);self.assertIn('preview::composite_plan(&self.project,tick)',c)
if __name__=='__main__':unittest.main(verbosity=2)
