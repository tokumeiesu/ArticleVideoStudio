"""Host browser CDP reference. Does not execute AVS Dart or Rust."""
import base64, io, json, os, shutil, subprocess, tempfile, threading, time, unittest, urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Page(BaseHTTPRequestHandler):
 def do_GET(self):
  body=b'<html><body style="margin:0;background:transparent"><div id="box" style="width:100px;height:100px;background:rgba(240,60,20,.5)"></div><script>window.change=()=>document.getElementById("box").style.background="rgb(20,190,80)"</script></body></html>'
  self.send_response(200);self.send_header('Content-Type','text/html');self.send_header('Content-Length',str(len(body)));self.end_headers();self.wfile.write(body)
 def log_message(self,*args):pass
class WebSource(unittest.TestCase):
 def test_wiring(self):
  read=lambda f:(ROOT/f).read_text()
  a=read('Flutter/lib/platform/web_capture_adapter.dart');c=read('Flutter/lib/live_capture.dart');m=read('Flutter/lib/main.dart');d=read('Flutter/lib/media_source_dock.dart');r=read('Core/avs_core/src/lib.rs')
  for token in ['--remote-debugging-address=127.0.0.1','--remote-debugging-port=0','--user-data-dir=','Browser.setDownloadBehavior','Emulation.setDefaultBackgroundColorOverride','Page.captureScreenshot','rawStraightRgba','--mute-audio','u.userInfo.isEmpty','Browser.close']:self.assertIn(token,a)
  self.assertNotIn('--no-sandbox',a);self.assertNotIn('runInShell:true',a)
  for token in ['startWeb','s.polling','_publish(s,frame)','browser.close()','Duration(milliseconds:100)']:self.assertIn(token,c)
  self.assertIn("'op':'add_web_source'",m);self.assertIn('onWebStart:startWebSource',m);self.assertIn("['live_capture_v1']=='web'",d);self.assertIn('AddWebSource',r);self.assertIn('Some("display"|"web")',r)
  command=m.split("'op':'add_web_source'",1)[1].split('});',1)[0];self.assertNotIn('url',command);self.assertNotIn('address',command)
 def test_browser_rgba(self):
  try:import websocket;from PIL import Image
  except ImportError:self.skipTest('host websocket/Pillow unavailable')
  browser=shutil.which('chromium') or shutil.which('google-chrome');
  if not browser:self.skipTest('host Chromium unavailable')
  server=ThreadingHTTPServer(('127.0.0.1',0),Page);threading.Thread(target=server.serve_forever,daemon=True).start()
  try:
   with tempfile.TemporaryDirectory() as profile:
    args=[browser,'--headless','--remote-debugging-address=127.0.0.1','--remote-debugging-port=0',f'--user-data-dir={profile}','--no-first-run','--no-default-browser-check','--disable-extensions','--disable-sync','--mute-audio','--disable-background-networking','--disable-notifications','--window-size=768,432','about:blank']
    # Root-only isolated synthetic test environment; never added to product flags.
    if hasattr(os,'geteuid') and os.geteuid()==0:args.insert(1,'--no-sandbox')
    p=subprocess.Popen(args,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL);ws=None
    try:
     portfile=Path(profile)/'DevToolsActivePort';deadline=time.monotonic()+10
     while not portfile.exists() and time.monotonic()<deadline:time.sleep(.05)
     port=int(portfile.read_text().splitlines()[0]);opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));rows=json.load(opener.open(f'http://127.0.0.1:{port}/json/list',timeout=3));page=next(x for x in rows if x['type']=='page' and x['url']=='about:blank');ws=websocket.create_connection(page['webSocketDebuggerUrl'],timeout=5,suppress_origin=True);serial=0
     def call(method,params=None):
      nonlocal serial
      serial+=1;ws.send(json.dumps(dict(id=serial,method=method,params=params or {})))
      while True:
       r=json.loads(ws.recv())
       if r.get('id')==serial:
        self.assertNotIn('error',r,r);return r.get('result',{})
     call('Page.enable');call('Browser.setDownloadBehavior',{'behavior':'deny'});call('Emulation.setDeviceMetricsOverride',dict(width=768,height=432,deviceScaleFactor=1,mobile=False));call('Emulation.setDefaultBackgroundColorOverride',dict(color=dict(r=0,g=0,b=0,a=0)))
     nav=call('Page.navigate',{'url':f'http://127.0.0.1:{server.server_port}/'})
     if nav.get('errorText'):
      self.assertEqual(nav['errorText'],'net::ERR_BLOCKED_BY_ADMINISTRATOR');print('[LIMIT] HTTP navigation blocked by browser administration; testing synthetic document content only')
      call('Page.navigate',{'url':'about:blank'});tree=call('Page.getFrameTree');call('Page.setDocumentContent',{'frameId':tree['frameTree']['frame']['id'],'html':'<html><body style="margin:0;background:transparent"><div id="box" style="width:100px;height:100px;background:rgba(240,60,20,.5)"></div><script>window.change=()=>document.getElementById("box").style.background="rgb(20,190,80)"</script></body></html>'})
     deadline=time.monotonic()+5
     while time.monotonic()<deadline:
      if call('Runtime.evaluate',{'expression':'typeof window.change','returnByValue':True})['result'].get('value')=='function':break
      time.sleep(.05)
     self.assertEqual(call('Runtime.evaluate',{'expression':'typeof window.change','returnByValue':True})['result'].get('value'),'function')
     def frame():
      r=call('Page.captureScreenshot',dict(format='png',fromSurface=True,captureBeyondViewport=False));im=Image.open(io.BytesIO(base64.b64decode(r['data']))).convert('RGBA');self.assertEqual(im.size,(768,432));return im
     call('Emulation.setDefaultBackgroundColorOverride',dict(color=dict(r=0,g=0,b=0,a=0)));first=frame();self.assertEqual(first.getpixel((300,300)),(0,0,0,0));self.assertIn(first.getpixel((50,50))[3],range(126,130));call('Runtime.evaluate',{'expression':'window.change()'});second=frame();self.assertEqual(second.getpixel((50,50)),(20,190,80,255));self.assertEqual(second.getpixel((300,300))[3],0)
     call('Emulation.setDefaultBackgroundColorOverride',dict(color=dict(r=0,g=0,b=0,a=1)));third=frame();self.assertEqual(third.getpixel((300,300)),(0,0,0,255));print('[PASS] Chromium CDP: transparent, dynamic and opaque 768x432 RGBA frames')
    finally:
     if ws:
      try:ws.send(json.dumps({'id':999999,'method':'Browser.close'}));p.wait(timeout=5)
      except Exception:pass
      ws.close()
     if p.poll() is None:p.terminate();p.wait(timeout=10)
     time.sleep(.3)
  finally:server.shutdown();server.server_close()
if __name__=='__main__':unittest.main()
