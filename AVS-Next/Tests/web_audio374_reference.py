"""Execute product JavaScript in Chromium; Dart/FFI wiring is source-only."""
import base64, json, math, os, shutil, struct, subprocess, tempfile, time, unittest, urllib.request
from pathlib import Path
R=Path(__file__).resolve().parents[1]
class WebAudio374(unittest.TestCase):
 def test_wiring(self):
  read=lambda f:(R/f).read_text()
  a=read('Flutter/lib/platform/web_capture_adapter.dart');c=read('Flutter/lib/live_capture.dart');m=read('Flutter/lib/main.dart');d=read('Flutter/lib/media_source_dock.dart')
  for t in ['Page.createIsolatedWorld','contextId','--mute-audio','if(audio)','rows.length>6','pcm.length!=3840','webAudioCapturePlatform']:self.assertIn(t,a)
  for t in ['s.pipe.publishPcm(pcm,pts)','Duration(milliseconds:40)','s.audioDropped=packet.dropped',"s.audioState='failed'",'_activeAudioIds.remove(id)']:self.assertIn(t,c)
  self.assertIn('webAudio=false',m);self.assertIn('audio:webAudio',m);self.assertIn('capturePathAudioActive',d)
  self.assertNotIn('getDisplayMedia',read('Flutter/lib/platform/web_audio374.dart'))
 def test_actual_chromium_pcm(self):
  self._actual_chromium_pcm(True)
 def test_android_script_main_world(self):
  self._actual_chromium_pcm(False)
 def _actual_chromium_pcm(self,isolated_world):
  import websocket
  browser=shutil.which('chromium');self.assertIsNotNone(browser)
  script=(R/'Flutter/lib/platform/web_audio374.dart').read_text().split("r'''",1)[1].split("'''",1)[0]
  with tempfile.TemporaryDirectory() as profile:
   args=[browser,'--headless','--remote-debugging-address=127.0.0.1','--remote-debugging-port=0',f'--user-data-dir={profile}','--mute-audio','--autoplay-policy=no-user-gesture-required','about:blank']
   if os.geteuid()==0:args.insert(1,'--no-sandbox') # test only
   p=subprocess.Popen(args,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL);ws=None
   try:
    portfile=Path(profile)/'DevToolsActivePort';deadline=time.monotonic()+10
    while not portfile.exists() and time.monotonic()<deadline:time.sleep(.05)
    port=int(portfile.read_text().splitlines()[0]);opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));rows=json.load(opener.open(f'http://127.0.0.1:{port}/json/list',timeout=3));ws=websocket.create_connection(next(x for x in rows if x['type']=='page')['webSocketDebuggerUrl'],timeout=5,suppress_origin=True);serial=0
    def call(method,params=None):
     nonlocal serial
     serial+=1;ws.send(json.dumps(dict(id=serial,method=method,params=params or {})))
     while True:
      r=json.loads(ws.recv())
      if r.get('id')==serial:self.assertNotIn('error',r,r);return r.get('result',{})
    frame=call('Page.getFrameTree')['frameTree']['frame']['id'];ctx=call('Page.createIsolatedWorld',dict(frameId=frame,worldName='avs-media-audio374'))['executionContextId']
    def ev(expr,isolated=isolated_world):
     params=dict(expression=expr,returnByValue=True,awaitPromise=True)
     if isolated:params['contextId']=ctx
     r=call('Runtime.evaluate',params);self.assertNotIn('exceptionDetails',r,r);return r['result'].get('value')
    self.assertTrue(ev(script));self.assertEqual(ev('globalThis.__avsAudio374.poll()')['blocks'],[]);self.assertEqual(ev('typeof globalThis.__avsAudio374',False),'undefined' if isolated_world else 'object')
    # One second stereo WAV: left 440Hz, right 880Hz. Blob in synthetic page.
    data=b''.join(struct.pack('<hh',int(12000*math.sin(2*math.pi*440*i/48000)),int(9000*math.sin(2*math.pi*880*i/48000))) for i in range(48000))
    wav=b'RIFF'+struct.pack('<I',36+len(data))+b'WAVEfmt '+struct.pack('<IHHIIHH',16,1,2,48000,192000,4,16)+b'data'+struct.pack('<I',len(data))+data
    self.assertTrue(ev("(async()=>{const a=document.createElement('audio');a.id='tone';a.loop=true;a.src=URL.createObjectURL(new Blob([Uint8Array.from(atob('"+base64.b64encode(wav).decode()+"'),c=>c.charCodeAt(0))],{type:'audio/wav'}));document.body.append(a);await a.play();return true})()",False))
    buf=b'';deadline=time.monotonic()+6
    while len(buf)<48000*4 and time.monotonic()<deadline:
     v=ev('globalThis.__avsAudio374.poll()');self.assertLessEqual(len(v['blocks']),6)
     for b in v['blocks']:
      pcm=base64.b64decode(b);self.assertEqual(len(pcm),3840);buf+=pcm
     time.sleep(.04)
    self.assertGreaterEqual(len(buf),48000*4)
    channels=list(zip(*struct.iter_unpack('<hh',buf[-48000*4:])))
    def amp(ch,f):return abs(sum(x*complex(math.cos(2*math.pi*f*i/48000),-math.sin(2*math.pi*f*i/48000)) for i,x in enumerate(ch)))*2/len(ch)
    # Polling can drop old blocks: do not assume phase continuity across block boundaries.
    # Measure each 20 ms PCM block at the source frequencies, allowing finite-window leakage.
    good=0
    for i in range(0,48000,960):
     l,r=(ch[i:i+960] for ch in channels)
     if amp(l,440)>5000 and amp(r,880)>4000 and amp(l,880)<1200 and amp(r,440)<1200:good+=1
    print('Correct stereo blocks',good,'/ 50');self.assertGreaterEqual(good,40)
    time.sleep(.5);v=ev('globalThis.__avsAudio374.poll()');self.assertEqual(len(v['blocks']),6);self.assertGreater(v['dropped'],0)
    ev("document.getElementById('tone').pause()",False);time.sleep(.35);ev('globalThis.__avsAudio374.poll()');time.sleep(.15);self.assertEqual(ev('globalThis.__avsAudio374.poll()')['blocks'],[])
    ev('globalThis.__avsAudio374.close()');print('[PASS] Chromium actual stereo PCM, queue bound, pause, muted browser; isolated world:',isolated_world)
   finally:
    if ws:ws.close()
    p.terminate();p.wait(timeout=10);time.sleep(.2)
if __name__=='__main__':unittest.main(verbosity=2)
