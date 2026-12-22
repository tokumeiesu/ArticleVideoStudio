"""Real persistent aiohttp subprocess transport; not an official inference test."""
import importlib.util, json, subprocess, sys, tempfile, time, unittest, urllib.request, urllib.error, http.cookiejar
from pathlib import Path
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python'
sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
MAIN='''import asyncio,argparse
from aiohttp import web
p=argparse.ArgumentParser();p.add_argument('--listen');p.add_argument('--port',type=int);p.add_argument('--disable-auto-launch',action='store_true');p.add_argument('--disable-all-custom-nodes',action='store_true');p.add_argument('--cpu',action='store_true');p.add_argument('--front-end-root');p.add_argument('--base-directory');a=p.parse_args()
assert a.cpu and a.disable_all_custom_nodes
async def main():
 app=web.Application();queue=[]
 async def index(r):return web.Response(text='<html>fixture</html>',content_type='text/html')
 async def info(r):return web.json_response({'EmptyImage':{'input':{}}})
 async def stats(r):return web.json_response({'system':{},'devices':[]})
 async def ws(r):
  s=web.WebSocketResponse();await s.prepare(r);await s.send_json({'type':'status','data':{}});await s.receive();return s
 async def prompt(r):queue.append(await r.json());return web.json_response({'prompt_id':'fixture'})
 async def history(r):return web.json_response({'fixture':queue})
 app.router.add_get('/',index);app.router.add_get('/object_info',info);app.router.add_get('/system_stats',stats);app.router.add_get('/ws',ws);app.router.add_post('/prompt',prompt);app.router.add_get('/history',history)
 runner=web.AppRunner(app,access_log=None);await runner.setup();await web.TCPSite(runner,a.listen,a.port).start();await asyncio.Event().wait()
asyncio.run(main())
'''
class Session(unittest.TestCase):
 def setUp(self):
  t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup);self.p=Path(t.name);self.nonce='a'*32
  for d in ('upstream','frontend','data'):(self.p/d).mkdir()
  (self.p/'upstream/main.py').write_text(MAIN)
  req=dict(op='mobile_backend_session508',nonce=self.nonce,commit='b'*40,source_sha256='c'*64,wheel_sha256='d'*64,pure_id=None)
  code='''import sys,json;from pathlib import Path
sys.path[:0]=json.loads(sys.argv[1]);import comfy_backend507 as b;p=Path(sys.argv[2]);b.run_server507(p,json.loads(sys.argv[3]),p/'upstream',p/'frontend',p/'data')'''
  self.proc=subprocess.Popen([sys.executable,'-B','-c',code,json.dumps(sys.path[:2]),str(self.p),json.dumps(req)],stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)
  self.addCleanup(self.stop)
  for _ in range(200):
   if (self.p/'result.json').exists():break
   if self.proc.poll() is not None:self.fail(self.proc.stderr.read().decode())
   time.sleep(.05)
  self.result=json.loads((self.p/'result.json').read_text());self.assertTrue(self.result['official_backend'],self.result);self.assertTrue(self.result['persistent']);self.assertFalse(self.result['runtime_ready']);self.url='http://127.0.0.1:'+str(self.result['port'])
  self.opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
 def stop(self):
  if self.proc.poll() is None:self.proc.terminate();self.proc.wait(timeout=10)
  self.proc.stderr.close()
 def get(self,path,headers=None,data=None):return self.opener.open(urllib.request.Request(self.url+path,headers=headers or {},data=data),timeout=5)
 def denied(self,path,headers=None,data=None):
  with self.assertRaises(urllib.error.HTTPError) as e:self.get(path,headers,data)
  self.assertEqual(e.exception.code,403);e.exception.close()
 def login(self):
  with self.get('/?avs_session='+self.nonce) as r:self.assertEqual(r.geturl(),self.url+'/');self.assertIn(b'<html>',r.read())
 def test_persistent_authenticated_queue(self):
  self.assertIsNone(self.proc.poll());self.login()
  with self.get('/prompt',{'Content-Type':'application/json'},b'{"fixture":1}') as r:self.assertEqual(json.load(r)['prompt_id'],'fixture')
  with self.get('/history') as r:self.assertEqual(json.load(r),{'fixture':[{'fixture':1}]})
  self.assertIsNone(self.proc.poll())
 def test_unauthenticated(self):
  self.denied('/object_info');self.denied('/?avs_session=bad');self.denied('/prompt',{'Content-Type':'application/json'},b'{}')
 def test_cross_origin_and_host(self):
  self.login();self.denied('/object_info',{'Origin':'http://evil.example'});self.denied('/object_info',{'Host':'localhost:'+str(self.result['port'])})
 def test_token_header(self):
  with self.get('/system_stats',{'X-AVS-Session':self.nonce}) as r:self.assertEqual(json.load(r)['devices'],[])
  self.denied('/system_stats',{'X-AVS-Session':'b'*32})
 def test_real_shutdown(self):
  self.login();self.stop();self.assertIsNotNone(self.proc.poll())
  with self.assertRaises(urllib.error.URLError):self.get('/object_info')
 def test_cookie_websocket(self):
  import asyncio,aiohttp
  async def exchange():
   async with aiohttp.ClientSession(cookie_jar=aiohttp.CookieJar(unsafe=True),trust_env=False) as s:
    with self.assertRaises(aiohttp.WSServerHandshakeError):await s.ws_connect(self.url+'/ws')
    async with s.get(self.url+'/?avs_session='+self.nonce) as r:self.assertEqual(r.status,200)
    async with s.ws_connect(self.url+'/ws',origin=self.url) as ws:self.assertEqual((await ws.receive_json(timeout=3))['type'],'status')
    with self.assertRaises(aiohttp.WSServerHandshakeError):await s.ws_connect(self.url+'/ws',origin='http://evil.example')
  asyncio.run(exchange())
if __name__=='__main__':unittest.main()
