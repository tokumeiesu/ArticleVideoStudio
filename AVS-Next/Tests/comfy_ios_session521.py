"""Host execution of the iOS embedding lifecycle with official-shaped fixtures.
No actual iOS, upstream inference or GPU claim."""
import json, os, sys, time, unittest, tempfile, subprocess, urllib.request, urllib.error, shlex
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];A=ROOT/'Flutter/assets/embedded_python';sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
import comfy_ios_session521 as m

MAIN='''import asyncio, threading, time, argparse, queue, json
from pathlib import Path
from types import SimpleNamespace
from aiohttp import web
p=argparse.ArgumentParser();p.add_argument('--listen');p.add_argument('--port',type=int);p.add_argument('--disable-auto-launch',action='store_true');p.add_argument('--disable-all-custom-nodes',action='store_true');p.add_argument('--cpu',action='store_true');p.add_argument('--front-end-root');p.add_argument('--base-directory');p.add_argument('--models-directory');a=p.parse_args()
assert a.cpu and a.disable_all_custom_nodes
out=Path(a.base_directory)/'output';out.mkdir()
class Queue:
 def __init__(self):self.items=queue.Queue();self.remaining=0;self.history={};self.lock=threading.Lock()
 def get(self,timeout):
  try:return self.items.get(timeout=timeout)
  except queue.Empty:return None
 def get_tasks_remaining(self):
  with self.lock:return self.remaining
 def put(self,x):
  with self.lock:self.remaining+=1;self.items.put(x)
 def done(self,x):
  time.sleep(.4);(out/(x+'.png')).write_bytes(b'fixture PNG');self.history[x]={'status':{'status_str':'success','completed':True},'outputs':{'1':{'images':[{'type':'output','filename':x+'.png'}]}}}
  with self.lock:self.remaining-=1

def prompt_worker(q,server):
 while True:
  item=q.get(timeout=1000)
  if item is not None:q.done(item)

def start_comfyui(asyncio_loop=None):
 q=Queue();server=SimpleNamespace(prompt_queue=q);app=web.Application()
 async def index(r):return web.Response(text='<html>fixture</html>')
 async def info(r):return web.json_response({'EmptyImage':{}})
 async def stats(r):return web.json_response({'system':{},'devices':[]})
 async def ws(r):
  s=web.WebSocketResponse();await s.prepare(r);await s.send_json({'type':'status','data':{}});await s.receive();return s
 async def post(r):
  value=(await r.json())['id'];q.put(value);return web.json_response({'prompt_id':value})
 async def history(r):return web.json_response(q.history)
 async def status(r):return web.json_response({'queue_running':[1] if q.get_tasks_remaining() else [],'queue_pending':[]})
 app.router.add_get('/',index);app.router.add_get('/object_info',info);app.router.add_get('/system_stats',stats);app.router.add_get('/ws',ws);app.router.add_post('/prompt',post);app.router.add_get('/history',history);app.router.add_get('/queue',status)
 threading.Thread(target=prompt_worker,daemon=True,args=(q,server)).start()
 async def start_all():
  runner=web.AppRunner(app,shutdown_timeout=.1);await runner.setup();await web.TCPSite(runner,a.listen,a.port).start();await asyncio.Event().wait()
 return asyncio_loop,server,start_all
if __name__=='__main__':
 start_comfyui()
 raise AssertionError('CLI entry executed')
'''
ASYNC=MAIN.replace('def prompt_worker(q,server):\n while True:\n  item=q.get(timeout=1000)\n  if item is not None:q.done(item)', '''def prompt_worker(q,server):
 asyncio.run(prompt_worker_loop(q,server))
async def prompt_worker_loop(q,server):
 running=set();changed=asyncio.Event()
 async def run_prompt(item):await asyncio.to_thread(q.done,item)
 while True:
  for task in list(running):
   if task.done():running.remove(task);task.result()
  item=q.get(timeout=0)
  if item is not None:
   task=asyncio.create_task(run_prompt(item));running.add(task)
  try:await asyncio.wait_for(changed.wait(),.08)
  except asyncio.TimeoutError:pass''')

class Contract(unittest.TestCase):
 def test_sync_and_async(self):
  for s in (MAIN,ASYNC):self.assertIsNotNone(m.compile_main521(s,'main.py'))
 def test_unknown_upstream(self):
  for s in (MAIN.replace('while True:','while 1:'),MAIN.replace('timeout=1000','block=True'),MAIN.replace('target=prompt_worker','target=other'),MAIN.replace("if __name__=='__main__':","if False:"),ASYNC.replace('changed.wait()','other.wait()')):
   with self.assertRaises(ValueError):m.compile_main521(s,'main.py')
 def test_concat(self):
  files='comfy_source480 comfy_frontend481 comfy_mobile492 comfy_mobile493 comfy_model_store509 comfy_manager_commands518 comfy_gpu527 comfy_backend507 comfy_ios_identity521 comfy_ios_session521'.split();code='\n'.join((A/(n+'.py')).read_text() for n in files);self.assertLess(len(code.encode()),200000);ns={};exec(code,ns);self.assertIn('iOS session only',json.loads(ns['dispatch']('{"op":"mobile_backend_preflight507","ios_session521":true}'))['error'])
 def test_pre_start_stop(self):
  with tempfile.TemporaryDirectory() as tmp:
   p=Path(tmp);(p/'stop521').write_text('a'*32);r=m.run_ios_server521(p,{'nonce':'a'*32},p,p,p,m.compile_main521(MAIN,'main.py'));self.assertTrue(r['worker_stopped']);self.assertFalse(r['started']);self.assertTrue(r['requires_restart'])
 def test_approval(self):
  with self.assertRaises(ValueError):m.launch_ios521({'approved':True})
 def test_bridge_seal(self):
  with tempfile.TemporaryDirectory() as tmp:
   p=Path(tmp);c=p/'main.c';exe=p/'test';c.write_text('''#include <stdlib.h>
extern char *avs_python_compile_graph(const char*,const char*,const char*);
extern char *avs_python_run_session521(const char*,const char*,const char*);
extern void avs_python_free(char*);
int main(int argc,char**argv){const char *s="def dispatch(raw): return raw";char*p=avs_python_compile_graph(argv[1],s,"before");if(!p)return 1;avs_python_free(p);p=avs_python_run_session521(argv[1],s,"session");if(!p)return 2;avs_python_free(p);if(avs_python_compile_graph(argv[1],s,"after"))return 3;if(avs_python_run_session521(argv[1],s,"again"))return 4;return 0;}''')
   flags=shlex.split(subprocess.check_output(['python3-config','--embed','--cflags','--ldflags'],text=True));minor='.'.join(map(str,sys.version_info[:2]));subprocess.run(['cc','-pthread',f'-DAVS_PY_MINOR="{minor}"',str(ROOT/'Adapters/iOS/ApplePythonBridge264.c'),str(c),'-o',str(exe),*flags],check=True);subprocess.run([str(exe),sys.base_prefix],check=True,timeout=15)

class Live(unittest.TestCase):
 def launch(self,source):
  t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup);self.p=Path(t.name);self.nonce='a'*32
  for d in ('upstream','frontend','data','ai-runtime/comfy-upstream-v1'):(self.p/d).mkdir(parents=True)
  (self.p/'upstream/main.py').write_text(source)
  req=dict(op='mobile_backend_session508',nonce=self.nonce,commit='b'*40,source_sha256='c'*64,wheel_sha256='d'*64,pure_id=None,root=str(self.p/'ai-runtime/comfy-upstream-v1'),shared_models509=True,ios_session521=True)
  script='''import sys,json,os;from pathlib import Path
sys.path[:0]=json.loads(sys.argv[1]);import comfy_ios_session521 as m;p=Path(sys.argv[2]);req=json.loads(sys.argv[3]);tree=p/'upstream';cwd=os.getcwd();r=m.run_ios_server521(p,req,tree,p/'frontend',p/'data',m.compile_main521((tree/'main.py').read_text(),str(tree/'main.py')));assert os.getcwd()==cwd;(p/'returned.json').write_text(json.dumps(r));print('process still running after backend return',flush=True)'''
  self.proc=subprocess.Popen([sys.executable,'-B','-c',script,json.dumps(sys.path[:2]),str(self.p),json.dumps(req)],stdout=subprocess.PIPE,stderr=subprocess.PIPE);self.addCleanup(self.kill)
  for _ in range(200):
   if (self.p/'result.json').exists():break
   if self.proc.poll() is not None:self.fail(self.proc.stderr.read().decode())
   time.sleep(.05)
  r=json.loads((self.p/'result.json').read_text());self.assertTrue(r['official_backend'],r);self.assertTrue(r['ios_session521']);self.url='http://127.0.0.1:'+str(r['port']);self.client=urllib.request.build_opener(urllib.request.ProxyHandler({}))
 def kill(self):
  if self.proc.poll() is None:self.proc.kill();self.proc.wait(timeout=5)
  self.proc.stdout.close();self.proc.stderr.close()
 def request(self,path,data=None,auth=True):
  return self.client.open(urllib.request.Request(self.url+path,data=data,headers={'X-AVS-Session':self.nonce,'Content-Type':'application/json'} if auth else {}),timeout=3)
 def stop(self):
  (self.p/'stop521').write_text(self.nonce);stdout,stderr=self.proc.communicate(timeout=15);self.assertEqual(self.proc.returncode,0,stderr.decode());self.assertIn(b'process still running',stdout);r=json.loads((self.p/'returned.json').read_text());self.assertTrue(r['worker_stopped']);self.assertTrue(r['requires_restart']);self.assertTrue(r['stopped']);
  with self.assertRaises(urllib.error.URLError):self.request('/object_info')
 def test_sync_drain_and_archive(self):
  self.launch(MAIN)
  with self.request('/prompt',b'{"id":"first"}') as r:self.assertEqual(json.load(r)['prompt_id'],'first')
  self.stop();a=json.loads((self.p/'outputs511.json').read_text());self.assertEqual(a['outputs'][0]['path'],'first.png')
 def test_async_drain_and_archive(self):
  self.launch(ASYNC)
  with self.request('/prompt',b'{"id":"async"}') as r:self.assertEqual(json.load(r)['prompt_id'],'async')
  self.stop();a=json.loads((self.p/'outputs511.json').read_text());self.assertEqual(a['outputs'][0]['path'],'async.png')
 def test_auth_and_stop_token(self):
  self.launch(MAIN)
  with self.assertRaises(urllib.error.HTTPError) as e:self.request('/object_info',auth=False)
  self.assertEqual(e.exception.code,403);e.exception.close();(self.p/'stop521').write_text('b'*32);time.sleep(.3);self.assertIsNone(self.proc.poll());self.stop()
 def test_drain_rejects_new_jobs(self):
  self.launch(MAIN)
  with self.request('/prompt',b'{"id":"first"}') as r:r.read()
  (self.p/'stop521').write_text(self.nonce);time.sleep(.2)
  with self.assertRaises(urllib.error.HTTPError) as e:self.request('/prompt',b'{"id":"late"}')
  self.assertEqual(e.exception.code,503);e.exception.close();self.stop();self.assertFalse((self.p/'data/output/late.png').exists())

if __name__=='__main__':unittest.main(verbosity=2)
