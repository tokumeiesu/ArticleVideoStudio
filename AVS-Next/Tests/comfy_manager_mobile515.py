"""Mobile official Manager dependency + session contract. Fixture wheel and HTTP server, not upstream runtime."""
import importlib.util,json,shutil,subprocess,sys,time,unittest,zipfile,urllib.request
from pathlib import Path
from unittest.mock import patch
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python';sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
import comfy_mobile493 as m,comfy_native495 as c,comfy_backend507 as b

def load(name):
 spec=importlib.util.spec_from_file_location(name+'_515fixture',Path(__file__).with_name(name+'.py'));mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod);return mod
f=load('comfy_mobile493');native=load('comfy_native494');session=load('comfy_session508')
class ManagerMobile(unittest.TestCase):
 def setUp(self):
  original=f.f.FrontendTests.make_source
  def source(obj,commit):
   p=original(obj,commit);a=p/'source.zip'
   with zipfile.ZipFile(a,'a') as z:z.writestr('ComfyUI-'+commit+'/manager_requirements.txt','# official\ncomfyui-manager==4.2.2 # pin\n')
   receipt=p/'receipt.json';v=json.loads(receipt.read_text());v.update(sha256=m.digest(a),bytes=a.stat().st_size);receipt.write_text(json.dumps(v));return p
  with patch.object(f.f.FrontendTests,'make_source',source):
   self.f=f.MobileDependencyTests();self.f.setUp()
  self.addCleanup(self.f.doCleanups);self.root=self.f.root;self.candidate=self.f.candidate
  d=self.f.site/'torch-2.5.dist-info';d.mkdir();(d/'METADATA').write_text('Name: torch\nVersion: 2.5\n')
  self.stage=self.candidate/'.native-download-test';self.stage.mkdir();self.req=dict(self.f.req,manager515=True,stage=self.stage.name)
  self.target=patch.object(c,'target494',return_value=native.ANDROID);self.target.start();self.addCleanup(self.target.stop)
  self.make();self.req['catalog']['comfyui-manager']=['4.2.2'];self.req['catalog']['managerleaf']=['1.0'];self.f.make('managerleaf','1.0')
  for p in self.f.stage.glob('*.whl'):shutil.copy2(p,self.stage/p.name)
 def make(self,code='VERSION="4.2.2"\n'):
  fn='comfyui_manager-4.2.2-py3-none-any.whl';p=self.f.stage/fn;dist='comfyui_manager-4.2.2.dist-info/'
  with zipfile.ZipFile(p,'w') as z:
   z.writestr('comfyui_manager/__init__.py',code);z.writestr(dist+'METADATA','Name: comfyui-manager\nVersion: 4.2.2\nRequires-Dist: managerleaf>=1\n');z.writestr(dist+'WHEEL','Wheel-Version: 1.0\nRoot-Is-Purelib: true\nTag: py3-none-any\n')
  w=dict(filename=fn,size=p.stat().st_size,digests={'sha256':m.digest(p)},url='https://files.pythonhosted.org/packages/test/'+fn,packagetype='bdist_wheel',yanked=False)
  self.req['releases']['comfyui-manager==4.2.2']=c.metadata495(dict(self.req,name='comfyui-manager',version='4.2.2',raw=json.dumps(dict(info=dict(name='comfyui-manager',version='4.2.2',requires_dist=['managerleaf>=1']),urls=[w]))))['release']
 def apply(self):
  draft=c.plan495(self.req);self.assertEqual(draft['state'],'draft',draft);return c.stage495(dict(self.req,id=draft['id'],plan=draft['plan']))
 def approval(self,row):return dict(self.req,pure_id=None,closure_id514=row['id'],closure_receipt514=row['closure_receipt514'],shared_models509=False)
 def test_separate_exact_requirements(self):
  normal=self.f.apply();row=self.apply();self.assertTrue(row['manager515']);self.assertEqual(row['packages'],4);self.assertEqual(row['blockers'],[]);self.assertEqual(c.status495(self.req),row);self.assertEqual(m.status493(self.f.req),normal)
  self.assertNotIn('comfyui_manager',sys.modules);self.assertTrue((self.candidate/'mobile-manager-closure515'/row['id']/'site/comfyui_manager/__init__.py').exists())
 def test_no_combined_mode(self):
  for req in (dict(self.req,registry513=True),dict(self.req,manager515='true')):
   with self.assertRaises(ValueError):m.context493(req)
 def test_approved_closure_and_snapshot(self):
  row=self.apply();req=self.approval(row)
  with patch.object(b,'bundled_sites492',return_value=[self.f.site]):
   _,_,_,_,site,issues=b.inputs507(req);self.assertEqual(issues,[])
   with self.assertRaisesRegex(ValueError,'must not share'):b.inputs507(dict(req,shared_models509=True))
  out=self.root.parent/'snapshot';out.mkdir();copy=b.snapshot_dependencies514(req,site,out);self.assertEqual(m.inventory(copy),m.inventory(site))
  with self.assertRaisesRegex(ValueError,'changed'):b.registry_closure514(dict(req,closure_receipt514='0'*64))
 def test_old_cache_preserved_after_hash_failure(self):
  old=self.apply();(self.stage/'comfyui_manager-4.2.2-py3-none-any.whl').write_bytes(b'bad')
  with self.assertRaisesRegex(ValueError,'hash/size'):self.apply()
  self.assertEqual(c.status495(self.req),old)
 def test_missing_dependency_refuses_launch(self):
  self.req['catalog']['managerleaf']=[];row=self.apply();self.assertTrue(row['blockers'])
  with self.assertRaisesRegex(ValueError,'unresolved'):b.registry_closure514(self.approval(row))
 def test_tamper_rejected(self):
  self.apply();(self.candidate/'prepared480/tree/manager_requirements.txt').write_text('comfyui-manager==9')
  with self.assertRaisesRegex(ValueError,'changed'):c.status495(self.req)
 def test_ios_no_runtime(self):
  with patch.object(c,'target494',return_value=native.IOS):
   row=self.apply();self.assertFalse(row['executed']);self.assertTrue(row['manager515'])
   with self.assertRaisesRegex(ValueError,'signed iOS'):b.registry_closure514(self.approval(row))
 def test_no_unapproved_launch(self):
  with patch.object(b.sys,'platform','android'):
   with self.assertRaisesRegex(ValueError,'Manager session approval'):b.launch507(dict(self.req,disposable_process=True,approved=True,op='mobile_backend_session508'))
 def backend(self,with_version):
  row=self.apply();site,_=b.registry_closure514(self.approval(row));p=self.root.parent/'backend';p.mkdir()
  for name in ('upstream','frontend','data'):(p/name).mkdir()
  code=session.MAIN.replace('a=p.parse_args()',"p.add_argument('--enable-manager',action='store_true');a=p.parse_args()\nimport comfyui_manager\nassert a.enable_manager and comfyui_manager.VERSION=='4.2.2'\nimport subprocess,sys,json\nassert any(x['name']=='managerleaf' for x in json.loads(subprocess.check_output([sys.executable,'-m','pip','list','--format=json'])))\nassert subprocess.run([sys.executable,'-m','pip','install','managerleaf>=1'],capture_output=True).returncode==0\nassert subprocess.run([sys.executable,'-m','pip','install','avs-impossible-missing-package518'],capture_output=True).returncode!=0")
  if with_version:code=code.replace('runner=web.AppRunner',"app.router.add_get('/v2/manager/version',lambda r: web.json_response({'version':comfyui_manager.VERSION}));runner=web.AppRunner")
  (p/'upstream/main.py').write_text(code)
  req=dict(self.approval(row),op='mobile_backend_session508',manager_approved515=True,nonce='a'*32)
  cmd='import sys,json;from pathlib import Path;sys.path[:0]=json.loads(sys.argv[1]);import comfy_backend507 as b;p=Path(sys.argv[2]);b.run_server507(p,json.loads(sys.argv[3]),p/"upstream",p/"frontend",p/"data")'
  proc=subprocess.Popen([sys.executable,'-B','-c',cmd,json.dumps([str(A),str(A/'Packaging-E11c-25.0.zip'),str(site)]),str(p),json.dumps(req)],stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)
  try:
   for _ in range(200):
    if (p/'result.json').exists():break
    if proc.poll() is not None:self.fail(proc.stderr.read().decode())
    time.sleep(.05)
   v=json.loads((p/'result.json').read_text());self.assertEqual(v['official_backend'],with_version,v);self.assertTrue(v['manager515'])
   if with_version:
    self.assertEqual(json.loads((p/'pip-requests519.json').read_text())['requirements'],['avs-impossible-missing-package518'])
    self.assertTrue(v['manager_verified515']);self.assertTrue(v['manager_pip_metadata518']);self.assertFalse(v['manager_git518']);self.assertEqual(v['manager_version515'],'4.2.2');self.assertFalse(v['shared_models509']);self.assertTrue(v['websocket_verified'])
    opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));url='http://127.0.0.1:'+str(v['port'])+'/v2/manager/version'
    with opener.open(urllib.request.Request(url,headers={'X-AVS-Session':'a'*32}),timeout=5) as res:self.assertEqual(json.load(res)['version'],'4.2.2')
   else:self.assertIn('Manager version API unavailable',v['error'])
  finally:
   if proc.poll() is None:proc.terminate();proc.wait(timeout=10)
   proc.stderr.close()
 def test_actual_fixture_manager_http(self):self.backend(True)
 def test_generic_backend_not_manager_success(self):self.backend(False)
 def test_mobile_combined_source(self):
  src='\n'.join((A/n).read_text() for n in ('comfy_source480.py','comfy_frontend481.py','comfy_mobile492.py','comfy_mobile493.py','comfy_native494.py','comfy_native495.py','comfy_model_store509.py','comfy_manager_commands518.py','comfy_gpu527.py','comfy_backend507.py'))
  self.assertLess(len(src.encode()),200000);ns={};exec(compile(src,'bundle515','exec'),ns);ns['target494']=lambda:native.ANDROID;ns['bundled_sites492']=lambda:[self.f.site]
  result=json.loads(ns['dispatch'](json.dumps(dict(self.req,op='mobile_closure_plan495'))));self.assertTrue(result['ok'],result);self.assertEqual(result['recipe'],c.plan495(self.req))
if __name__=='__main__':unittest.main(verbosity=2)
