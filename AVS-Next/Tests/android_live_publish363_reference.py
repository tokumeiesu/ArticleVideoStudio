"""Actual asynchronous worker with encoded fixtures, overflow and runner wiring."""
import pathlib,subprocess,tempfile,unittest,shutil,socket,time,os,ssl,threading
from android_flv361_reference import run,tags,hashes
R=pathlib.Path(__file__).resolve().parents[1]
def tls_proxy(port,cert,key,backend=None):
 # TLS endpoint is bound before sender starts. No internet traffic.
 listener=socket.socket();listener.bind(('127.0.0.1',port));listener.listen(1);listener.settimeout(10)
 ctx=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER);ctx.minimum_version=ssl.TLSVersion.TLSv1_2;ctx.load_cert_chain(cert,key)
 state=[]
 def server():
  try:
   with listener:
    raw,_=listener.accept();raw.settimeout(10)
    with raw,ctx.wrap_socket(raw,server_side=True) as client:
     if backend is None:
      state.append(client.recv(4096));return
     with socket.create_connection(('127.0.0.1',backend),timeout=5) as target:
      target.settimeout(10)
      def up():
       try:
        while True:
         b=client.recv(65536)
         if not b:break
         target.sendall(b)
       except (OSError,ssl.SSLError):pass
       finally:
        try:target.shutdown(socket.SHUT_WR)
        except OSError:pass
      thread=threading.Thread(target=up,daemon=True);thread.start()
      try:
       while True:
        b=target.recv(65536)
        if not b:break
        client.sendall(b)
      except (OSError,ssl.SSLError):pass
      finally:thread.join(10)
  except (OSError,ssl.SSLError) as e:state.append(type(e).__name__)
 t=threading.Thread(target=server,daemon=True);t.start();return t,state

def freeport():
 with socket.socket() as s:s.bind(('127.0.0.1',0));return s.getsockname()[1]
class LivePublish(unittest.TestCase):
 @unittest.skipUnless(all(shutil.which(x) for x in ['kotlinc','java','ffmpeg','keytool','openssl']),'tools missing')
 def test_roundtrip(self):
  with tempfile.TemporaryDirectory() as tmp:
   root=pathlib.Path(tmp);jar=root/'test.jar'
   run('kotlinc',R/'Adapters/Android/AvsEncodedJournal359.kt',R/'Adapters/Android/AvsEnhancedFlv360.kt',R/'Adapters/Android/AvsRtmpPublisher362.kt',R/'Adapters/Android/AvsLivePublish363.kt',R/'Tests/AndroidLivePublish363Test.kt',R/'Tests/AndroidEnhancedFlv361Test.kt','-include-runtime','-d',jar)
   cert=root/'cert.pem';tlskey=root/'key.pem';trust=root/'trust.p12'
   run('openssl','req','-x509','-newkey','rsa:2048','-nodes','-keyout',tlskey,'-out',cert,'-days','2','-subj','/CN=localhost','-addext','subjectAltName=DNS:localhost')
   run('keytool','-importcert','-noprompt','-alias','local','-file',cert,'-keystore',trust,'-storetype','PKCS12','-storepass','testpass')
   jvm=['java',f'-Djavax.net.ssl.trustStore={trust}','-Djavax.net.ssl.trustStorePassword=testpass']
   for codec,opts in [('hvc1',['-c:v','libx265','-x265-params','bframes=0:pools=1:frame-threads=1:keyint=30','-preset','ultrafast']),('av01',['-c:v','libaom-av1','-cpu-used','8','-lag-in-frames','0','-g','30'])]:
    fixture=root/(codec+'.flv');run('ffmpeg','-v','error','-f','lavfi','-i','testsrc2=size=160x96:rate=30:duration=2','-f','lavfi','-i','sine=frequency=440:sample_rate=48000:duration=2',*opts,'-pix_fmt','yuv420p','-threads','2','-c:a','aac','-ac','2','-f','flv',fixture)
    d=root/codec;d.mkdir();lines=[]
    for t,ts,payload in tags(fixture):
     if t==9:
      mode=payload[0]&15
      if mode==0:(d/'video.csd').write_bytes(payload[5:]);continue
      if mode not in (1,3):continue
      key=int((payload[0]>>4)&7==1);data=payload[5:]
      if codec=='hvc1' and mode==1:assert data[:3]==b'\0\0\0';data=data[3:]
      track=0
     elif t==8:
      if payload[1]==0:(d/'audio.csd').write_bytes(payload[2:]);continue
      assert payload[1]==1;data=payload[2:];track=1;key=1
     else:continue
     name=f'p{len(lines)}';(d/name).write_bytes(data);lines.append(f'{track} {ts*1000} {key} {name}')
    (d/'packets.txt').write_text('\n'.join(lines)+'\n')
    run('java','-cp',jar,'AndroidEnhancedFlv361TestKt',d,'video/'+('hevc' if codec=='hvc1' else codec))
    for tls in (False,):
     port=freeport();out=d/('received-tls.flv' if tls else 'received.flv');url=f'rtmp://127.0.0.1:{port}/live/test'
     p=subprocess.Popen(['ffmpeg','-v','error','-listen','1','-i',url,'-map','0','-c','copy','-f','flv',str(out)],stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)
     try:
      time.sleep(.4);endpoint=freeport() if tls else port
      if tls:proxy,state=tls_proxy(endpoint,cert,tlskey,port)
      sender=subprocess.run([*jvm,'-cp',str(jar),'AndroidLivePublish363TestKt',str(d/'test.mp4.avsrec'),str(endpoint)],capture_output=True,timeout=20)
      self.assertEqual(sender.returncode,0,sender.stderr.decode())
      _,err=p.communicate(timeout=15);print(codec,'TLS' if tls else 'RTMP',sender.stdout.decode().strip(),err.decode().strip())
      for stream in ('0:v:0','0:a:0'):self.assertEqual(hashes(fixture,stream),hashes(out,stream))
      if tls:proxy.join(12);self.assertFalse(proxy.is_alive());self.assertEqual(state,[])
     finally:
      if p.poll() is None:p.kill();p.communicate()
    run('java','-cp',jar,'AndroidLivePublish363TestKt',str(d/'test.mp4.avsrec'))
 def test_runner_and_wiring(self):
  import importlib.util
  spec=importlib.util.spec_from_file_location('a',R/'Adapters/Android/build_adapter.py');a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
  with tempfile.TemporaryDirectory() as tmp:
   k=pathlib.Path(tmp)/'android/app/src/main/kotlin/com/avs/MainActivity.kt';k.parent.mkdir(parents=True);k.write_text('package com.avs\n\nclass MainActivity : FlutterActivity() {}\n');a.install_studio_adjacent(pathlib.Path(tmp));f=k.with_name('AvsLivePublish363.kt');self.assertTrue(f.is_file());f.unlink();a.install_studio_adjacent(pathlib.Path(tmp));self.assertTrue(f.is_file())
  k=(R/'Adapters/Android/AvsLiveRecord358.kt').read_text();self.assertLess(k.index('mux?.writeSampleData(tracks[i],b,info)'),k.index('publisher?.offer(packet)'));self.assertIn('check(!detached||file!=null)',k);self.assertIn('else journal=AvsEncodedJournal359.Writer',k);self.assertLess(k.index('hybridMux?.append(packet)'),k.index('publisher?.offer(packet)'))
  r=(R/'Flutter/lib/live_recording.dart').read_text();self.assertIn('streamKey:android?stream?._androidKey:null',r);self.assertIn('stream?.bitrate??settings.bitrate',r);self.assertIn('native.onDetached=networkHealth?.markDetached',r)
if __name__=='__main__':unittest.main(verbosity=2)
