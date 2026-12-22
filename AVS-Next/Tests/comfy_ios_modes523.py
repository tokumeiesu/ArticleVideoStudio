"""Host tests for iOS approved node/Manager modes, not device or upstream inference."""
import json, subprocess, sys, time, unittest, urllib.request, urllib.error
from pathlib import Path
from unittest.mock import patch
import importlib.util
import comfy_manager_mobile515 as mf
import comfy_mobile_registry513 as rf
import comfy_native495 as c
import comfy_backend507 as b
import comfy_mobile493 as m
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python'
spec_fixture=importlib.util.spec_from_file_location('avs_ios523_fixture',Path(__file__).with_name('comfy_ios_session521.py'));fixture=importlib.util.module_from_spec(spec_fixture);spec_fixture.loader.exec_module(fixture);MAIN=fixture.MAIN
spec=importlib.util.spec_from_file_location('avs_ios523_runtime',A/'comfy_ios_session521.py');i=importlib.util.module_from_spec(spec);spec.loader.exec_module(i)

class Modes(unittest.TestCase):
 def manager(self):
  f=mf.ManagerMobile();f.setUp();self.addCleanup(f.doCleanups)
  return f
 def registry(self):
  f=rf.Combined();f.setUp();self.addCleanup(f.doCleanups);return f
 def ios_closure(self,f):
  with patch.object(c,'target494',return_value=mf.native.IOS):return f.apply()
 def test_manager_ios_closure(self):
  f=self.manager();row=self.ios_closure(f);req=dict(f.approval(row),ios_session521=True)
  env=m.default_environment()
  with patch.object(m,'default_environment',return_value=env),patch.object(c,'target494',return_value=mf.native.IOS),patch.object(b.sys,'platform','ios'),patch.object(b,'bundled_sites492',return_value=[f.f.site]):
   _,_,_,_,site,issues=b.inputs507(req);self.assertEqual(issues,[]);self.assertTrue((site/'comfyui_manager/__init__.py').exists())
   with self.assertRaisesRegex(ValueError,'changed'):b.inputs507(dict(req,closure_receipt514='0'*64))
 def test_signed_dependency_remains_blocked(self):
  f=self.manager();row=self.ios_closure(f);req=dict(f.approval(row),ios_session521=True)
  with patch.object(c,'status495',return_value=dict(row,signed_build_inputs=[{'name':'native'}])),patch.object(b.sys,'platform','ios'):
   with self.assertRaisesRegex(ValueError,'signed iOS'):b.registry_closure514(req)
 def test_android_target_rejected_for_ios(self):
  f=self.manager();row=f.apply();req=dict(f.approval(row),ios_session521=True)
  with patch.object(c,'status495',return_value=row),patch.object(b.sys,'platform','ios'):
   with self.assertRaisesRegex(ValueError,'signed iOS'):b.registry_closure514(req)
 def test_unapproved_modes(self):
  for req in ({'registry513':True},{'manager515':True}):
   with patch.object(i.sys,'platform','ios'):
    with self.assertRaisesRegex(ValueError,'approval'):i.launch_ios521(dict(req,approved=True,ios_session521=True,disposable_process=False))
 def test_model_policy(self):
  for req in ({'manager515':True,'shared_models509':True},{'registry513':True,'shared_models509':False}):
   with self.assertRaisesRegex(ValueError,'model store policy'):i.ios_inputs521(req)
 def test_full_source(self):
  f=self.registry();src=f.combined_source();marker=(A/'comfy_model_store509.py').read_text();src=src.replace(marker,'\n'.join((A/n).read_text() for n in ('comfy_native494.py','comfy_native495.py'))+'\n'+marker,1)+'\n'+(A/'comfy_ios_identity521.py').read_text()+'\n'+(A/'comfy_ios_session521.py').read_text()
  self.assertLess(len(src.encode()),200000);ns={};exec(compile(src,'ios523','exec'),ns);self.assertIn('iOS session only',json.loads(ns['dispatch']('{"op":"mobile_backend_preflight507","ios_session521":true}'))['error'])
 def live(self,manager,version=True):
  if manager:
   f=self.manager();row=self.ios_closure(f);req=dict(f.approval(row),manager_approved515=True,ios_session521=True);base=f.root.parent
   site=f.candidate/'mobile-manager-closure515'/row['id']/'site';names=[]
   source=MAIN.replace('a=p.parse_args()',"p.add_argument('--enable-manager',action='store_true');a=p.parse_args()\nimport comfyui_manager,subprocess,sys\nassert a.enable_manager and comfyui_manager.VERSION=='4.2.2'\nassert subprocess.run([sys.executable,'-m','pip','install','managerleaf>=1'],capture_output=True).returncode==0\nassert subprocess.run([sys.executable,'-m','pip','install','avs-missing-fixture523'],capture_output=True).returncode!=0")
   if version:source=source.replace('threading.Thread(target=prompt_worker',"app.router.add_get('/v2/manager/version',lambda r:web.json_response({'version':comfyui_manager.VERSION}))\n threading.Thread(target=prompt_worker")
  else:
   f=self.registry();f.stage_node('2.0.0',code='NODE_CLASS_MAPPINGS={"Fixture523":object}');row=f.apply();base=f.base;req=dict(f.req,pure_id=row['id'],registry_sha513=row['registry_sha513'],registry_approved513=True,shared_models509=True,ios_session521=True)
   site=f.f.candidate/'mobile-registry-dependencies513'/row['id']/'site';source=MAIN.replace('a=p.parse_args()',"p.add_argument('--whitelist-custom-nodes',nargs='+');a=p.parse_args()\nimport runpy\nassert a.whitelist_custom_nodes==['demo']\nloaded=runpy.run_path(str(Path(a.base_directory)/'custom_nodes/demo/__init__.py'))['NODE_CLASS_MAPPINGS']").replace("{'EmptyImage':{}}","{name:{} for name in loaded}")
  p=base/'live523';p.mkdir();tree=p/'upstream';tree.mkdir();static=p/'frontend';static.mkdir();data=p/'data';data.mkdir();req.update(op='mobile_backend_session508',nonce='a'*32)
  copy=b.snapshot_dependencies514(req,site,p)
  if not manager:
   names=b.snapshot_nodes513(req,data)
   root=p/'ai-runtime/comfy-upstream-v1';root.mkdir(parents=True);req['root']=str(root)
  (tree/'main.py').write_text(source)
  code='''import sys,json,subprocess;from pathlib import Path
sys.path[:0]=json.loads(sys.argv[1]);import comfy_ios_session521 as m;p=Path(sys.argv[2]);req=json.loads(sys.argv[3]);tree=p/'upstream';original=subprocess.Popen
try:r=m.run_ios_server521(p,req,tree,p/'frontend',p/'data',m.compile_main521((tree/'main.py').read_text(),str(tree/'main.py')),json.loads(sys.argv[4]))
finally:assert subprocess.Popen is original
(p/'returned.json').write_text(json.dumps(r))'''
  proc=subprocess.Popen([sys.executable,'-B','-c',code,json.dumps([str(A),str(A/'Packaging-E11c-25.0.zip'),str(copy)]),str(p),json.dumps(req),json.dumps(names)],stdout=subprocess.PIPE,stderr=subprocess.PIPE)
  try:
   for _ in range(200):
    if (p/'result.json').exists():break
    if proc.poll() is not None:self.fail(proc.stderr.read().decode())
    time.sleep(.05)
   result=json.loads((p/'result.json').read_text());self.assertEqual(result['official_backend'],version,result)
   if not version:
    self.assertIn('Manager version API',result['error']);proc.communicate(timeout=15);self.assertNotEqual(proc.returncode,0);return
   self.assertEqual(result['shared_models509'],not manager);self.assertTrue(result['websocket_verified'])
   if manager:
    self.assertTrue(result['manager_verified515'])
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));request=urllib.request.Request('http://127.0.0.1:'+str(result['port'])+'/avs/session522',data=b'park',headers={'X-AVS-Session':'a'*32})
    with self.assertRaises(urllib.error.HTTPError) as error:opener.open(request,timeout=3)
    self.assertEqual(error.exception.code,409);error.exception.close()
   else:
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));request=urllib.request.Request('http://127.0.0.1:'+str(result['port'])+'/object_info',headers={'X-AVS-Session':'a'*32})
    with opener.open(request,timeout=3) as response:self.assertEqual(json.load(response),{'Fixture523':{}})
   (p/'stop521').write_text('a'*32);_,err=proc.communicate(timeout=15);self.assertEqual(proc.returncode,0,err.decode());self.assertTrue(json.loads((p/'returned.json').read_text())['worker_stopped'])
   self.assertFalse((p/'pip-requests519.json').exists())
  finally:
   if proc.poll() is None:proc.kill();proc.wait(timeout=5)
   proc.stdout.close();proc.stderr.close()
 def test_live_registry(self):self.live(False)
 def test_live_manager(self):self.live(True)
 def test_manager_missing_api(self):self.live(True,False)
if __name__=='__main__':unittest.main(verbosity=2)
