"""Mobile Manager handoff: actual bundled source, fixture HTTPS, real files."""
import json, tempfile, unittest, os, sys, subprocess, time, urllib.request
from pathlib import Path
import importlib.util
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python'
sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
spec=importlib.util.spec_from_file_location('fixture512',Path(__file__).with_name('comfy_registry_mobile512.py'))
f=importlib.util.module_from_spec(spec);spec.loader.exec_module(f)
SOURCE=(A/'comfy_models478.py').read_text()+'\n_manager_model_path516=path_for\n'+f.SOURCE
CODE=compile(SOURCE,'bundle516','exec')
class ManagerHandoff(unittest.TestCase):
 def setUp(self):
  self.f=f.MobileRegistry();self.f.setUp();self.addCleanup(self.f.doCleanups)
  self.f.step=self.step;self.base=self.f.base;self.root=self.f.root
  self.parent=self.base/'comfy-mobile-backend507';self.parent.mkdir()
  self.session=self.make_session('session-one');self.data=self.session/'data'
 def step(self,req,responses=None):
  ns={};exec(CODE,ns,ns);return json.loads(ns['dispatch'](json.dumps(dict(req,root=str(self.root),transport_stage=self.f.stage.name,responses=responses or {}))))
 def make_session(self,name,**kw):
  p=self.parent/name;(p/'data').mkdir(parents=True);(p/'result.json').write_text(json.dumps(dict(official_backend=True,manager515=True,manager_verified515=True,persistent=True,http_verified=True,websocket_verified=True,shared_models509=False,nonce='a'*32)|kw));return p
 def registry(self,name='demo',folder='local'):
  p=self.data/'custom_nodes'/folder;p.mkdir(parents=True);(p/'__init__.py').write_text('raise RuntimeError("local must not run")');(p/'.tracking').write_text('__init__.py');(p/'pyproject.toml').write_text(f'[project]\nname="{name}"\nversion="1.0.0"');return p
 def github(self):
  p=self.data/'custom_nodes/gitlocal';g=p/'.git';g.mkdir(parents=True);(p/'__init__.py').write_text('LOCAL');(g/'config').write_text('[remote "origin"]\nurl=https://github.com/Owner/Demo.git\n');(g/'HEAD').write_text(f.SHA);return p
 def model(self,name='test.safetensors',data=b'fixture'):
  p=self.data/'models/checkpoints'/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(data);return p
 def plan(self,**kw):return self.f.drive('comfy_registry_manager_plan516',**kw)
 def item(self,kind,row,**kw):return self.f.drive('comfy_registry_manager_item516',**(dict(kind=kind,item=row,session=self.session.name,approved=True)|kw))
 def test_only_verified_manager(self):
  self.make_session('session-normal',manager515=False);self.make_session('session-failed',official_backend=False);self.make_session('session-shared',shared_models509=True)
  self.assertEqual(self.plan()['session'],self.session.name)
  for name in ('session-normal','session-failed','session-shared','../escape'):
   with self.assertRaises(ValueError):self.plan(session=name)
 def test_latest_verified(self):
  p=self.make_session('session-new');os.utime(p/'result.json',ns=(10**19-1,10**19-1));self.assertEqual(self.plan()['session'],p.name);self.assertEqual(self.plan(session=self.session.name)['session'],self.session.name)
 def test_real_registry_and_model_import(self):
  self.registry();self.model();plan=self.plan();row=plan['nodes'][0];result=self.item('node',row);self.assertFalse(result['executed']);self.assertEqual(result['item']['id'],'demo');self.assertGreater(len(self.f.calls),1)
  dest=self.base/'comfy-registry485/node-demo'/('1.0.0-'+result['item']['sha256'])/'tree/__init__.py';self.assertNotIn('local must not run',dest.read_text())
  self.assertEqual(self.item('model',plan['models'][0])['item']['state'],'imported');self.assertEqual((self.base/'comfy-models-v1/models/checkpoints/test.safetensors').read_bytes(),b'fixture')
  self.assertEqual(self.plan()['nodes'][0]['state'],'cached');self.assertEqual(self.plan()['models'][0]['state'],'cached')
 def test_github_fixed_commit(self):
  self.github();row=self.plan()['nodes'][0];result=self.item('node',row);self.assertEqual(result['item']['version'],f.SHA);self.assertFalse(result['item']['github']['track_default']);self.assertIn('https://codeload.github.com/owner/demo/zip/'+f.SHA,self.f.calls)
 def test_approval_and_stale(self):
  p=self.model();row=self.plan()['models'][0]
  with self.assertRaises(ValueError):self.item('model',row,approved=False)
  p.write_bytes(b'altered')
  with self.assertRaises(ValueError):self.item('model',row)
  self.assertFalse((self.base/'comfy-models-v1/models/checkpoints/test.safetensors').exists())
 def test_no_overwrite(self):
  self.model();row=self.plan()['models'][0];p=self.base/'comfy-models-v1/models/checkpoints/test.safetensors';p.parent.mkdir(parents=True);p.write_bytes(b'other')
  with self.assertRaises(ValueError):self.item('model',row)
  self.assertEqual(p.read_bytes(),b'other')
 def test_duplicate_case_conflict(self):
  self.model('x.gguf');row=self.plan()['models'][0];self.model('X.gguf');self.assertTrue(all(x['state']=='conflict' for x in self.plan()['models']))
  with self.assertRaises(ValueError):self.item('model',row)
 def test_reject_symlink_data(self):
  p=self.make_session('session-linked');(p/'data').rmdir();(p/'data').symlink_to(self.data);self.assertEqual(self.plan()['session'],self.session.name)
  with self.assertRaises(ValueError):self.plan(session=p.name)
 def test_partial_retry_per_item(self):
  self.registry();self.github();plan=self.plan();rows={r['kind']:r for r in plan['nodes']};self.item('node',rows['registry']);old=self.f.fixture
  self.f.fixture=lambda url:OSError('offline') if url.startswith('https://codeload.github.com') else old(url)
  with self.assertRaises(ValueError):self.item('node',rows['github'])
  self.assertEqual({r['kind']:r['state'] for r in self.plan()['nodes']},{'registry':'cached','github':'missing'})
  self.f.fixture=old;self.item('node',rows['github']);self.assertTrue(all(r['state']=='cached' for r in self.plan()['nodes']))
 def test_linked_model_parent_refused(self):
  self.model();row=self.plan()['models'][0];outside=self.base/'outside';outside.mkdir();(self.base/'comfy-models-v1').symlink_to(outside)
  with self.assertRaises(ValueError):self.item('model',row)
  self.assertEqual(list(outside.iterdir()),[])
 def test_empty_and_no_active_session(self):
  (self.session/'result.json').unlink();self.assertIsNone(self.plan()['session'])
 def test_stopped_http_manager_handoff(self):
  # Actual loopback process creates files via a fixture Manager route, then
  # writes the same verified result.json used by Android. No official inference.
  spec=importlib.util.spec_from_file_location('fixture508',Path(__file__).with_name('comfy_session508.py'));mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod)
  p=self.parent/'session-live';p.mkdir();(p/'data').mkdir();(p/'frontend').mkdir();(p/'upstream').mkdir()
  main=mod.MAIN.replace('a=p.parse_args()',"p.add_argument('--enable-manager',action='store_true');a=p.parse_args()")
  main=main.replace(' runner=web.AppRunner',""" async def install(r):
  from pathlib import Path
  base=Path(a.base_directory);n=base/'custom_nodes/local';n.mkdir(parents=True);(n/'__init__.py').write_text('LOCAL');(n/'.tracking').write_text('__init__.py');(n/'pyproject.toml').write_text('[project]\\nname="demo"\\nversion="1.0.0"');m=base/'models/checkpoints/from_manager.gguf';m.parent.mkdir(parents=True);m.write_bytes(b'manager model');return web.json_response({'ok':True})
 app.router.add_get('/v2/manager/version',lambda r:web.json_response({'version':'4.2.2'}));app.router.add_post('/fixture/install',install)
 runner=web.AppRunner""")
  (p/'upstream/main.py').write_text(main)
  req=dict(op='mobile_backend_session508',manager515=True,manager_approved515=True,shared_models509=False,nonce='b'*32,commit='c'*40,source_sha256='d'*64,wheel_sha256='e'*64)
  cmd='import sys,json;from pathlib import Path;sys.path[:0]=json.loads(sys.argv[1]);import comfy_backend507 as b;p=Path(sys.argv[2]);b.run_server507(p,json.loads(sys.argv[3]),p/"upstream",p/"frontend",p/"data")'
  proc=subprocess.Popen([sys.executable,'-B','-c',cmd,json.dumps([str(A),str(A/'Packaging-E11c-25.0.zip')]),str(p),json.dumps(req)],stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)
  try:
   for _ in range(150):
    if (p/'result.json').exists():break
    if proc.poll() is not None:self.fail(proc.stderr.read().decode())
    time.sleep(.05)
   v=json.loads((p/'result.json').read_text());self.assertTrue(v['manager_verified515'],v)
   opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));url='http://127.0.0.1:'+str(v['port'])+'/fixture/install'
   with opener.open(urllib.request.Request(url,data=b'{}',headers={'X-AVS-Session':'b'*32}),timeout=5) as response:self.assertTrue(json.load(response)['ok'])
  finally:
   if proc.poll() is None:proc.terminate();proc.wait(timeout=10)
   proc.stderr.close()
  self.session=p;plan=self.plan(session=p.name);self.assertEqual(plan['nodes'][0]['id'],'demo');self.assertEqual(plan['models'][0]['path'],'checkpoints/from_manager.gguf')
  self.item('node',plan['nodes'][0]);self.item('model',plan['models'][0]);self.assertEqual((self.base/'comfy-models-v1/models/checkpoints/from_manager.gguf').read_bytes(),b'manager model')
 def test_source_size(self):self.assertLess(len(SOURCE.encode()),192000)
if __name__=='__main__':unittest.main(verbosity=2)
