"""FFmpeg tee host reference; not Flutter/AVS runtime."""
import json,pathlib,re,socket,ssl,subprocess,tempfile,threading,time,unittest,shutil
from live_recording350_reference import FF,FP,args,boxes
ROOT=pathlib.Path(__file__).resolve().parents[1]
SRC=(ROOT/'Flutter/lib/live_recording.dart').read_text()
MP4=re.search(r"const liveDualMp4='([^']+)'",SRC)[1]
FLV=re.search(r"const liveDualFlv='([^']+)'",SRC)[1]
def quote(s):return "'"+str(s).replace("'","'\\''")+"'"
def tee(path,url,extra=''):
 return MP4+quote('file:'+str(path))+'|['+FLV+extra+']'+quote(url)
def encode(hevc):
 return [*args('liveStreamHevc' if hevc else 'liveStreamAv1'),'-pix_fmt','yuv420p','-g','60','-keyint_min','60','-b:v','400k','-minrate','400k','-maxrate','400k','-bufsize','800k',*args('liveStreamMux')[:8],'-flags','+global_header','-f','tee']
def inspect(path):
 ss=json.loads(subprocess.check_output([FP,'-v','error','-count_frames','-show_streams','-of','json',str(path)],timeout=10))['streams'];v=next(x for x in ss if x['codec_type']=='video');a=next(x for x in ss if x['codec_type']=='audio');return v,a

def hashes(path):
 return [x.split(',')[-1].strip() for x in subprocess.check_output([FF,'-v','error','-xerror','-i',str(path),'-map','0:v:0','-f','framemd5','-'],timeout=20).decode().splitlines() if x and not x.startswith('#')]

class Dual(unittest.TestCase):
 @unittest.skipUnless(FF and FP,'FFmpeg unavailable')
 def test_dual_rtmp(self):
  for hevc in (True,False):
   with self.subTest(hevc=hevc),tempfile.TemporaryDirectory() as td:
    td=pathlib.Path(td);mp4=td/"record ' pipe| and\\slash.mp4";out=td/'received.mkv'
    # Mirror exclusive reservation; tee opens only this new empty file.
    with mp4.open('xb'):pass
    with socket.create_server(('127.0.0.1',0)) as reserve:port=reserve.getsockname()[1]
    url=f'rtmp://127.0.0.1:{port}/live/test-only';extra=':rtmp_enhanced_codecs='+('hvc1' if hevc else 'av01')
    with open(td/'rx.log','w+b') as rl,open(td/'tx.log','w+b') as sl:
     rec=subprocess.Popen([FF,'-hide_banner','-loglevel','error','-nostdin','-listen','1','-i',url,'-map','0:v:0','-map','0:a:0','-c','copy',str(out)],stdout=subprocess.DEVNULL,stderr=rl)
     try:
      time.sleep(.4);self.assertIsNone(rec.poll())
      p=subprocess.run([FF,*args('liveRecordPrefix'),'-f','lavfi','-i','testsrc2=s=160x90:r=30','-f','lavfi','-i','sine=f=440:r=48000','-map','0:v:0','-map','1:a:0','-t','2',*encode(hevc),tee(mp4,url,extra)],stdout=subprocess.DEVNULL,stderr=sl,timeout=25)
      self.assertEqual(p.returncode,0);rec.wait(timeout=15)
     finally:
      if rec.poll() is None:rec.kill();rec.wait(timeout=5)
      for log in (sl,rl):log.seek(0);print(log.read().decode(errors='replace')[-400:])
    for f in (mp4,out):
     v,a=inspect(f);self.assertEqual((v['codec_name'],v['nb_read_frames']),('hevc' if hevc else 'av1','60'));self.assertEqual((a['codec_name'],a['sample_rate'],a['channels']),('aac','48000',2));subprocess.run([FF,'-v','error','-xerror','-i',str(f),'-f','null','-'],check=True,timeout=20)
    self.assertIn(b'moov',boxes(mp4));self.assertNotIn(b'moof',boxes(mp4));self.assertEqual(hashes(mp4),hashes(out));print('60 decoded frames match across MP4 and RTMP',hevc)
 @unittest.skipUnless(FF and shutil.which('openssl'),'FFmpeg/openssl unavailable')
 def test_tls_reject(self):
  with tempfile.TemporaryDirectory() as td:
   td=pathlib.Path(td);subprocess.run(['openssl','req','-x509','-newkey','rsa:2048','-nodes','-keyout',str(td/'key'),'-out',str(td/'cert'),'-days','1','-subj','/CN=localhost','-addext','subjectAltName=DNS:localhost'],capture_output=True,check=True,timeout=10)
   ctx=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER);ctx.load_cert_chain(td/'cert',td/'key')
   for trusted,host in [(False,'localhost'),(True,'wrong.invalid')]:
    with socket.create_server(('127.0.0.1',0)) as server:
     server.settimeout(5);seen=[]
     def serve():
      try:
       c,_=server.accept();c.settimeout(4)
       with c,ctx.wrap_socket(c,server_side=True) as tls:seen.append(tls.recv(1))
      except (ssl.SSLError,OSError):seen.append(b'')
     t=threading.Thread(target=serve);t.start();mp4=td/'test.mp4';mp4.unlink(missing_ok=True)
     extra=f':tls_verify=1:verifyhost={host}:rw_timeout=5000000:tcp_nodelay=1:rtmp_enhanced_codecs=hvc1'+(f':ca_file={td}/cert' if trusted else '')
     p=subprocess.run([FF,*args('liveRecordPrefix'),'-f','lavfi','-i','color=s=64x64:r=30','-f','lavfi','-i','anullsrc=r=48000:cl=stereo','-map','0:v:0','-map','1:a:0','-t','0.2',*encode(True),tee(mp4,f'rtmps://127.0.0.1:{server.getsockname()[1]}/live/test-only',extra)],capture_output=True,timeout=15)
     t.join(6);self.assertFalse(t.is_alive());self.assertNotEqual(p.returncode,0);self.assertEqual(seen,[b'']);self.assertTrue(mp4.exists())
 @unittest.skipUnless(FF and FP,'FFmpeg unavailable')
 def test_local_probe(self):
  for hevc in (True,False):
   with tempfile.TemporaryDirectory() as td:
    td=pathlib.Path(td);mp4=td/'sample.mp4';flv=td/'sample.flv'
    subprocess.run([FF,*args('liveRecordPrefix'),'-f','lavfi','-i','color=s=160x90:r=30','-f','lavfi','-i','anullsrc=r=48000:cl=stereo','-map','0:v:0','-map','1:a:0','-t','0.2',*encode(hevc),tee(mp4,'file:'+str(flv))],capture_output=True,check=True,timeout=15)
    for f in (mp4,flv):self.assertEqual(inspect(f)[0]['nb_read_frames'],'6')
 def test_wiring(self):
  m=(ROOT/'Flutter/lib/main.dart').read_text();e=(ROOT/'Flutter/lib/platform/live_encoder.dart').read_text()
  for token in ['destination.create(exclusive:true)','stream.dualArgs','dualOutputArgs:','localProbe:true','-flags','+global_header','onfail=abort','tls_verify=1','verifyhost=a.rtmps.youtube.com','if(stream==null&&left>0)','await verifyFinalHybrid(destination)']:self.assertIn(token,SRC)
  for token in ['recordTogether','simultaneousRecording:simultaneousRecording','if(recordTogether)_recordStop=stop','録画・配信停止']:self.assertIn(token,m)
  self.assertIn('for(final file in [primary,if(dualOutputArgs!=null)second])',e)
if __name__=='__main__':unittest.main(verbosity=2)
