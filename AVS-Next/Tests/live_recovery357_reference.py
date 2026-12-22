"""Real FFmpeg FIFO/tee host reference, no Flutter or external network."""
from live_dual356_reference import FF,FP,MP4,FLV,quote,encode,inspect,hashes,boxes
import pathlib,re,socket,subprocess,tempfile,time,unittest,ssl,threading,shutil
ROOT=pathlib.Path(__file__).resolve().parents[1]
SRC=(ROOT/'Flutter/lib/live_recording.dart').read_text()
FIFO=re.search(r"const liveNetworkFifoOptions='([^']+)'",SRC)[1]
def mux(path,url,hevc,local=False):
 flv=FLV if local else FLV.replace('onfail=abort','onfail=ignore')
 extra='' if local else ':rtmp_enhanced_codecs='+('hvc1' if hevc else 'av01')
 return MP4+quote('file:'+str(path))+'|['+flv+':use_fifo=1'+extra+']'+quote(url)
def cmd(path,url,hevc,secs,local=False):
 return [FF,'-hide_banner','-loglevel','info','-nostats','-nostdin','-n','-xerror',*(['-re'] if not local else []),'-f','lavfi','-i','testsrc2=s=160x90:r=30','-f','lavfi','-i','sine=f=440:r=48000','-map','0:v:0','-map','1:a:0','-t',str(secs),*encode(hevc),'-fifo_options',FIFO,mux(path,url,hevc,local)]
def port():
 with socket.create_server(('127.0.0.1',0)) as s:return s.getsockname()[1]
def check_record(tc,path,frames):
 v,a=inspect(path);tc.assertEqual(int(v['nb_read_frames']),frames);tc.assertEqual((a['codec_name'],a['channels']),('aac',2));tc.assertIn(b'moov',boxes(path));tc.assertNotIn(b'moof',boxes(path));subprocess.run([FF,'-v','error','-xerror','-i',str(path),'-f','null','-'],check=True,timeout=15)
class Recovery(unittest.TestCase):
 def test_local_fifo_preflight(self):
  for hevc in (True,False):
   with tempfile.TemporaryDirectory() as d:
    d=pathlib.Path(d);mp4=d/'a.mp4';flv=d/'b.flv'
    subprocess.run(cmd(mp4,'file:'+str(flv),hevc,2,True),capture_output=True,check=True,timeout=20)
    check_record(self,mp4,60);self.assertEqual(hashes(mp4),hashes(flv));print('strict local FIFO dual',hevc,60)
 def test_reconnect_and_record(self):
  for hevc in (True,False):
   with tempfile.TemporaryDirectory() as d:
    d=pathlib.Path(d);mp4=d/'a.mp4';rxfile=d/'rx.mkv';url=f'rtmp://127.0.0.1:{port()}/live/test-only';log=d/'tx.log'
    with log.open('wb') as txlog,(d/'rx.log').open('wb') as rxlog:
     tx=subprocess.Popen(cmd(mp4,url,hevc,8),stdout=subprocess.DEVNULL,stderr=txlog);rx=None
     try:
      deadline=time.monotonic()+5
      while b'Error opening' not in log.read_bytes() and time.monotonic()<deadline and tx.poll() is None:time.sleep(.025)
      self.assertIn(b'Error opening',log.read_bytes());rx=subprocess.Popen([FF,'-hide_banner','-loglevel','error','-nostdin','-listen','1','-i',url,'-c','copy',str(rxfile)],stderr=rxlog,stdout=subprocess.DEVNULL)
      self.assertEqual(tx.wait(timeout=20),0);rx.wait(timeout=10)
     finally:
      for p in (tx,rx):
       if p and p.poll() is None:p.kill();p.wait(timeout=5)
    self.assertIn(b'Recovery successful',log.read_bytes());check_record(self,mp4,240);v,a=inspect(rxfile);self.assertGreater(int(v['nb_read_frames']),0);self.assertEqual(v['codec_name'],'hevc' if hevc else 'av1');subprocess.run([FF,'-v','error','-xerror','-i',str(rxfile),'-f','null','-'],check=True,timeout=15);print('recovered',hevc,'record=240, received=',v['nb_read_frames'])
 def test_permanent_failure_keeps_recording(self):
  with tempfile.TemporaryDirectory() as d:
   path=pathlib.Path(d)/'a.mp4';url=f'rtmp://127.0.0.1:{port()}/live/test-only'
   p=subprocess.run(cmd(path,url,True,8),capture_output=True,timeout=22);self.assertEqual(p.returncode,0);self.assertIn(b'Maximal number of 5 recovery attempts reached',p.stderr);self.assertIn(b'Slave muxer #1 failed',p.stderr);check_record(self,path,240);print('permanent failure: 240 local frames, bounded retries')
 @unittest.skipUnless(shutil.which('openssl'),'openssl unavailable')
 def test_fifo_tls_reject_keeps_mp4(self):
  with tempfile.TemporaryDirectory() as d:
   d=pathlib.Path(d);cert=d/'cert';key=d/'key';path=d/'record.mp4'
   subprocess.run(['openssl','req','-x509','-newkey','rsa:2048','-nodes','-keyout',str(key),'-out',str(cert),'-days','1','-subj','/CN=localhost','-addext','subjectAltName=DNS:localhost'],capture_output=True,check=True,timeout=10)
   ctx=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER);ctx.load_cert_chain(cert,key)
   with socket.create_server(('127.0.0.1',0)) as server:
    server.settimeout(.2);done=threading.Event();seen=[];attempts=[]
    def serve():
     while not done.is_set():
      try:c,_=server.accept()
      except TimeoutError:continue
      except OSError:break
      with c:
       c.settimeout(2);attempts.append(1)
       try:
        with ctx.wrap_socket(c,server_side=True) as tls:seen.append(tls.recv(1))
       except (ssl.SSLError,OSError):pass
    t=threading.Thread(target=serve);t.start()
    try:
     url=f'rtmps://127.0.0.1:{server.getsockname()[1]}/live/test-only';argv=cmd(path,url,True,3);argv[-1]=argv[-1].replace(':rtmp_enhanced_codecs=hvc1',':tls_verify=1:verifyhost=localhost:rw_timeout=5000000:tcp_nodelay=1:rtmp_enhanced_codecs=hvc1')
     result=subprocess.run(argv,capture_output=True,timeout=20)
    finally:done.set();t.join(4)
    self.assertFalse(t.is_alive());self.assertTrue(attempts);self.assertFalse(any(seen));self.assertEqual(result.returncode,0);self.assertIn(b'Peer certificate failed verification',result.stderr)
    check_record(self,path,90);print('untrusted TLS: no RTMP handshake, retained 90 frames')
 def test_wiring(self):
  m=(ROOT/'Flutter/lib/main.dart').read_text()
  for t in ['-fifo_options', 'liveNetworkFifoOptions','localProbe?liveDualFlv','onfail=ignore','use_fifo=1','recover_any_error=0','networkHealth?.add(chunk)','networkHealth?.finish()','tls_verify=1','verifyhost=a.rtmps.youtube.com','_line.length>=4096']:self.assertIn(t,SRC)
  for t in ['networkHealth:health','LiveNetworkEvent.detached','health.detached','result.droppedVideo']:self.assertIn(t,m)
  self.assertEqual(FIFO,'queue_size=120:drop_pkts_on_overflow=1:attempt_recovery=1:recovery_wait_time=1:max_recovery_attempts=5:restart_with_keyframe=1:recover_any_error=0')
if __name__=='__main__':unittest.main(verbosity=2)
