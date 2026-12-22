"""Actual local Enhanced RTMP roundtrip and untrusted TLS rejection; not AVS runtime."""
import json,pathlib,socket,ssl,subprocess,tempfile,threading,time,unittest,struct,shutil
from live_recording350_reference import args,FF,FP
ROOT=pathlib.Path(__file__).resolve().parents[1]
def command(v,a,hevc,url):
 return [FF,*args('liveRecordPrefix'),*args('liveRecordVideoInput'),'-video_size','160x90','-framerate','30','-i',f'tcp://127.0.0.1:{v}',*args('liveRecordAudioInput'),'-i',f'tcp://127.0.0.1:{a}','-map','0:v:0','-map','1:a:0',*args('liveStreamHevc' if hevc else 'liveStreamAv1'),'-pix_fmt','yuv420p','-g','60','-keyint_min','60','-b:v','400k','-minrate','400k','-maxrate','400k','-bufsize','800k',*args('liveStreamMux'),'-rtmp_enhanced_codecs','hvc1' if hevc else 'av01',url]
class Streaming(unittest.TestCase):
 @unittest.skipUnless(FF and FP,'FFmpeg unavailable')
 def test_actual_rtmp_receive(self):
  for hevc in (True,False):
   with self.subTest(hevc=hevc),tempfile.TemporaryDirectory() as td:
    td=pathlib.Path(td);output=td/'received.mkv';errors=[]
    with socket.create_server(('127.0.0.1',0)) as reserve:port=reserve.getsockname()[1]
    url=f'rtmp://127.0.0.1:{port}/live/test-only'
    with open(td/'receiver.log','w+b') as rl,open(td/'sender.log','w+b') as sl,socket.create_server(('127.0.0.1',0)) as vs,socket.create_server(('127.0.0.1',0)) as aus:
     vs.settimeout(8);aus.settimeout(8)
     rec=subprocess.Popen([FF,'-hide_banner','-loglevel','error','-nostdin','-listen','1','-i',url,'-map','0:v:0','-map','0:a:0','-c','copy',str(output)],stdout=subprocess.DEVNULL,stderr=rl);p=None
     try:
      time.sleep(.4);self.assertIsNone(rec.poll());p=subprocess.Popen(command(vs.getsockname()[1],aus.getsockname()[1],hevc,url),stdout=subprocess.DEVNULL,stderr=sl)
      with vs.accept()[0] as v:
       v.settimeout(8);frame=bytes([18,72,140,255])*(160*90);v.sendall(frame)
       with aus.accept()[0] as a:
        a.settimeout(8)
        def feed():
         try:
          for _ in range(100):a.sendall(struct.pack('<ff',.125,-.125)*960)
          a.shutdown(socket.SHUT_WR)
         except Exception as e:errors.append(e)
        t=threading.Thread(target=feed);t.start()
        try:
         for _ in range(59):v.sendall(frame)
         v.shutdown(socket.SHUT_WR)
        finally:t.join(timeout=15)
        self.assertFalse(t.is_alive());self.assertFalse(errors)
      self.assertEqual(p.wait(timeout=20),0);rec.wait(timeout=20)
     finally:
      for proc in (p,rec):
       if proc is not None and proc.poll() is None:proc.kill();proc.wait(timeout=5)
      if p is None or p.returncode or rec.returncode:
       for log in (sl,rl):log.seek(0);print(log.read().decode(errors='replace')[-1000:])
    v,a=json.loads(subprocess.check_output([FP,'-v','error','-count_frames','-show_streams','-of','json',str(output)],timeout=10))['streams']
    self.assertEqual((v['codec_name'],v['nb_read_frames']),('hevc' if hevc else 'av1','60'));self.assertEqual((a['codec_name'],a['sample_rate'],a['channels']),('aac','48000',2))
    subprocess.run([FF,'-v','error','-xerror','-i',str(output),'-f','null','-'],check=True,timeout=20)
 @unittest.skipUnless(FF and shutil.which('openssl'),'FFmpeg/openssl unavailable')
 def test_untrusted_tls_rejects_before_rtmp_handshake(self):
  with tempfile.TemporaryDirectory() as td:
   td=pathlib.Path(td);subprocess.run(['openssl','req','-x509','-newkey','rsa:2048','-nodes','-keyout',str(td/'key'),'-out',str(td/'cert'),'-days','1','-subj','/CN=localhost','-addext','subjectAltName=DNS:localhost'],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,check=True,timeout=10)
   context=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER);context.load_cert_chain(td/'cert',td/'key')
   for verify,trusted,host,expected in [('1',False,'localhost',b''),('0',False,'localhost',b'\x03'),('1',True,'localhost',b'\x03'),('1',True,'wrong.invalid',b'')]:
    with socket.create_server(('127.0.0.1',0)) as server:
     server.settimeout(5);received=[]
     def serve():
      try:
       c,_=server.accept();c.settimeout(4)
       with c:
        with context.wrap_socket(c,server_side=True) as tls:received.append(tls.recv(1))
      except (ssl.SSLError,OSError):received.append(b'')
     t=threading.Thread(target=serve);t.start();opts=args('liveStreamTls');opts[opts.index('-tls_verify')+1]=verify;opts[opts.index('-verifyhost')+1]=host
     if trusted:opts+=['-ca_file',str(td/'cert')]
     p=subprocess.run([FF,'-hide_banner','-loglevel','error','-f','lavfi','-i','color=s=64x64','-t','0.1','-c:v','libx265','-x265-params','pools=1','-f','flv',*opts,f'rtmps://127.0.0.1:{server.getsockname()[1]}/live/test-only'],capture_output=True,timeout=10)
     t.join(timeout=6);self.assertFalse(t.is_alive());self.assertNotEqual(p.returncode,0);self.assertEqual(received,[expected])
 def test_wiring(self):
  def read(n):return (ROOT/'Flutter/lib'/n).read_text()
  r,m,d,y=map(read,['live_recording.dart','main.dart','media_source_dock.dart','youtube_setup.dart'])
  for token in ['youtubeDestination(key)','if(stream==null&&left>0)','if(stream!=null)throw StateError','if(destination!=null){await verifyFinalHybrid(destination);}',"removeWhere((k,_)=>k.toUpperCase()=='FFREPORT')",'maxSide:width','-rtmp_enhanced_codecs']:self.assertIn(token,r)
  self.assertEqual(args('liveStreamTls')[:4],['-tls_verify','1','-verifyhost','a.rtmps.youtube.com']);self.assertNotIn('-crf',args('liveStreamHevc')+args('liveStreamAv1'));self.assertIn('flv',args('liveStreamMux'))
  self.assertIn('youtubeSetup.revision!=revisionKey',m);self.assertIn('確認して送信開始',m);self.assertIn('onStreamStop:stopLiveStream',m);self.assertIn('if(_streamStop!=null)return',m);self.assertIn('onPressed:session.ready?widget.onStart:null',y);self.assertIn('if(youtubeSetup!=null&&!streaming)',d)
if __name__=='__main__':unittest.main(verbosity=2)
