"""Host tests: real HTTP/WebSocket fixture, never official ComfyUI inference."""
import asyncio, importlib.util, json, os, subprocess, sys, tempfile, unittest
from pathlib import Path
from unittest.mock import patch
ASSETS=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python'
sys.path[:0]=[str(ASSETS),str(ASSETS/'Packaging-E11c-25.0.zip')]
# Explicit spec avoids test/implementation same-name collision.
spec=importlib.util.spec_from_file_location('backend507_impl',ASSETS/'comfy_backend507.py')
b=importlib.util.module_from_spec(spec);spec.loader.exec_module(b)

MAIN='''import argparse,asyncio
from aiohttp import web
p=argparse.ArgumentParser()
p.add_argument('--listen');p.add_argument('--port',type=int);p.add_argument('--disable-auto-launch',action='store_true');p.add_argument('--disable-all-custom-nodes',action='store_true');p.add_argument('--cpu',action='store_true');p.add_argument('--front-end-root');p.add_argument('--base-directory');a=p.parse_args()
assert a.disable_auto_launch and a.disable_all_custom_nodes and a.cpu and a.port==0 and a.listen=='127.0.0.1'
async def main():
 app=web.Application()
 async def info(r):return web.json_response(NODES)
 async def stats(r):return web.json_response({'system':{},'devices':[]})
 async def ws(r):
  assert r.query['clientId']=='a'*32
  s=web.WebSocketResponse();await s.prepare(r);await s.send_json(MESSAGE);await s.receive();return s
 app.router.add_get('/object_info',info);app.router.add_get('/system_stats',stats);app.router.add_get('/ws',ws)
 runner=web.AppRunner(app);await runner.setup();await web.TCPSite(runner,a.listen,a.port).start();await asyncio.Event().wait()
asyncio.run(main())
'''
class Tests(unittest.TestCase):
 def setUp(self):
  t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup);self.root=Path(t.name)/'comfy-mobile-backend507';self.root.mkdir();self.session=self.root/'session-test';self.session.mkdir();self.req=dict(session=str(self.session),nonce='a'*32,commit='b'*40,source_sha256='c'*64,wheel_sha256='d'*64,pure_id=None)
 def test_gate(self):
  with patch.object(b.sys,'platform','android'):
   for flags in [dict(approved=False,disposable_process=True),dict(approved=True,disposable_process=False)]:
    with self.assertRaisesRegex(ValueError,'approval'):b.launch507(dict(self.req,**flags))
  with self.assertRaisesRegex(ValueError,'Android'):b.launch507(dict(self.req,approved=True,disposable_process=True))
 def test_session(self):
  self.assertEqual(b.session507(self.req),self.session)
  for mod in [dict(nonce='bad'),dict(session=str(self.root)),dict(session='session-test')]:
   with self.assertRaises(ValueError):b.session507(dict(self.req,**mod))
  (self.session/'existing').touch()
  with self.assertRaises(ValueError):b.session507(self.req)
 def test_report(self):
  b.report507(self.session,self.req,official_backend=True,http_verified=True,websocket_verified=True,nodes=2)
  value=json.loads((self.session/'result.json').read_text());self.assertEqual(value['nonce'],self.req['nonce']);self.assertFalse(value['runtime_ready']);self.assertFalse(value['model_inference']);self.assertFalse((self.session/'result.tmp').exists())
 def fixture(self,nodes,message):
  tree=self.session/'upstream';tree.mkdir();static=self.session/'frontend';static.mkdir();data=self.session/'data';data.mkdir()
  (tree/'main.py').write_text('NODES='+repr(nodes)+'\nMESSAGE='+repr(message)+'\n'+MAIN)
  code='''import json,sys,importlib.util;from pathlib import Path
sys.path[:0]=json.loads(sys.argv[1]);p=Path(sys.argv[2]);s=importlib.util.spec_from_file_location('impl',Path(sys.path[0])/'comfy_backend507.py');m=importlib.util.module_from_spec(s);s.loader.exec_module(m);m.run_server507(p,json.loads(sys.argv[3]),p/'upstream',p/'frontend',p/'data')'''
  r=subprocess.run([sys.executable,'-B','-c',code,json.dumps(sys.path[:2]),str(self.session),json.dumps(self.req)],capture_output=True,text=True,timeout=20)
  self.assertEqual(r.returncode,0,r.stderr);return json.loads((self.session/'result.json').read_text())
 def test_real_http_ws(self):
  r=self.fixture({'EmptyImage':{'input':{}}},{'type':'status','data':{}});self.assertTrue(r['official_backend']);self.assertEqual(r['nodes'],1);self.assertTrue(r['websocket_verified']);self.assertFalse(r['model_inference'])
 def test_reject_empty_catalog(self):
  r=self.fixture({}, {'type':'status','data':{}});self.assertFalse(r['official_backend']);self.assertIn('API shape',r['error'])
 def test_reject_wrong_ws_message(self):
  r=self.fixture({'EmptyImage':{}},{'type':'not-status','data':{}});self.assertFalse(r['official_backend']);self.assertIn('WebSocket',r['error'])
 def test_preflight_never_launches(self):
  with patch.object(b.sys,'platform','ios'),patch.object(b,'inputs507',return_value=(None,None,[],None,None,['missing torch'])),patch.object(b,'launch507',side_effect=AssertionError('execution')):
   r=json.loads(b.dispatch(json.dumps(dict(self.req,op='mobile_backend_preflight507'))));self.assertTrue(r['ok']);self.assertEqual(r['recipe']['issues'],['missing torch']);self.assertFalse(r['recipe']['executed'])
 def test_actual_asset_preflight(self):
  spec=importlib.util.spec_from_file_location('fixture481',Path(__file__).with_name('comfy_frontend481.py'));fixture=importlib.util.module_from_spec(spec);spec.loader.exec_module(fixture)
  f=fixture.FrontendTests();f.setUp();self.addCleanup(f.doCleanups);wheel=f.wheel();f.install(wheel)
  req=dict(self.req,root=str(f.root),commit=f.commit,source_sha256=fixture.digest(f.candidate/'source.zip'),wheel_sha256=fixture.digest(wheel))
  site=self.session/'site';site.mkdir()
  with patch.object(b,'bundled_sites492',return_value=[site]),patch.object(b.sys,'platform','ios'):
   *_,issues=b.inputs507(req);self.assertTrue(any('torch' in x for x in issues))
   with self.assertRaisesRegex(ValueError,'identity changed'):b.inputs507(dict(req,source_sha256='0'*64))
   (f.candidate/'prepared480/tree/main.py').write_text('modified')
   with self.assertRaisesRegex(ValueError,'changed'):b.inputs507(req)
 def test_combined_dispatch(self):
  ns={};exec('\n'.join((ASSETS/f'comfy_{n}.py').read_text() for n in ['source480','frontend481','mobile492','mobile493','model_store509','backend507']),ns)
  result=json.loads(ns['dispatch'](json.dumps(dict(self.req,op='mobile_backend507',approved=True,disposable_process=True))))
  self.assertFalse(result['ok']);self.assertIn('Android',result['error'])
 def test_dependency_block(self):
  with patch.object(b.sys,'platform','android'),patch.object(b,'inputs507',return_value=(None,None,[],None,None,['missing aiohttp'])):
   with self.assertRaisesRegex(ValueError,'missing aiohttp'):b.launch507(dict(self.req,approved=True,disposable_process=True))
if __name__=='__main__':unittest.main()
