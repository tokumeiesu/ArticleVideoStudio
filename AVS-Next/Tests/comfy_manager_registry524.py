"""Combined Manager and enabled-node sessions, real wheel staging and fixture HTTP.
No upstream model inference, device linking, or signing is claimed."""
import io,json,shutil,subprocess,sys,time,unittest,urllib.request,zipfile
from pathlib import Path
from unittest.mock import patch
import comfy_manager_mobile515 as mf
import comfy_ios_modes523 as ios
import comfy_mobile_registry513 as rf
import comfy_mobile493 as m,comfy_native495 as c,comfy_backend507 as b,comfy_registry485 as r
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python'
class CombinedManager(unittest.TestCase):
 def setUp(self):
  f=self.f=mf.ManagerMobile();f.setUp();self.addCleanup(f.doCleanups)
  self.base=f.root.parent;self.stage_node();f.f.make('addon','1.0');f.req['catalog']['addon']=['1.0']
  wheel=f.f.stage/'addon-1.0-py3-none-any.whl'
  with zipfile.ZipFile(wheel) as z:contents={n:z.read(n) for n in z.namelist()}
  contents['addon/__init__.py']=b'NAME="Fixture524"\n'
  with zipfile.ZipFile(wheel,'w') as z:
   for n,value in contents.items():z.writestr(n,value)
  f.req['releases']['addon==1.0']['wheel'].update(size=wheel.stat().st_size,sha256=m.digest(wheel))
  shutil.copy2(wheel,f.stage/wheel.name)
  self.single=dict(f.req);self.req=dict(f.req,registry513=True,manager_registry524=True);f.req=self.req
 def stage_node(self,version='1.0.0',requirement='addon>=1'):
  data=io.BytesIO()
  with zipfile.ZipFile(data,'w') as z:
   z.writestr('__init__.py','import addon\nNODE_CLASS_MAPPINGS={"Fixture524":object}\n');z.writestr('requirements.txt',requirement+'\n');z.writestr('install.py','raise RuntimeError("must not run")')
  with patch.object(r,'fetch',side_effect=lambda url,host,limit,out:out.write(data.getvalue())):
   return r.store_candidate488(r.pack_dir(r.root_dir(self.base),'demo'),dict(id='demo',version=version,url='https://cdn.comfy.org/demo.zip',requirements=[]),'cdn.comfy.org')
 def apply(self,ios_target=False):
  if ios_target:
   with patch.object(c,'target494',return_value=mf.native.IOS):return self.f.apply()
  return self.f.apply()
 def request(self,row):
  return dict(self.f.approval(row),registry_sha513=row['registry_sha513'],op='mobile_backend_session508',manager_approved515=True,registry_approved513=True,nonce='a'*32)
 def test_combined_and_separate_cache(self):
  combined=self.apply();draft=c.plan495(self.single);single=c.stage495(dict(self.single,id=draft['id'],plan=draft['plan']))
  self.assertNotEqual(combined['id'],single['id']);self.assertTrue(combined['manager515']);self.assertEqual(combined['blockers'],[])
  self.assertEqual(c.status495(self.req),combined);self.assertEqual(c.status495(self.single),single)
  site,_=b.registry_closure514(self.request(combined));self.assertTrue((site/'addon/__init__.py').is_file());self.assertTrue((site/'comfyui_manager/__init__.py').is_file())
  self.assertEqual(site.parent.parent.name,'mobile-manager-registry-closure524')
  self.assertNotIn('addon',sys.modules)
 def test_approval_changes(self):
  row=self.apply();req=self.request(row);self.stage_node('2.0.0')
  self.assertIsNone(c.status495(self.req)['id'])
  with self.assertRaisesRegex(ValueError,'changed'):b.registry_closure514(req)
  self.assertTrue((self.f.candidate/'mobile-manager-registry-closure524'/row['id']).is_dir())
 def test_disabled_node_requires_new_mode(self):
  row=self.apply();node=r.candidates(self.base)[0];r.selection517(self.base,dict(id=node['id'],version=node['version'],sha256=node['sha256'],enabled=False))
  with self.assertRaisesRegex(ValueError,'no Registry candidates'):c.status495(self.req)
  draft=c.plan495(self.single);single=c.stage495(dict(self.single,id=draft['id'],plan=draft['plan']))
  self.assertNotIn('registry_sha513',single);self.assertNotEqual(single['id'],row['id'])
 def test_combined_concatenated_source(self):
  source='\n'.join((A/n).read_text() for n in ('comfy_source480.py','comfy_frontend481.py','comfy_mobile492.py'))+'\nimport types as _avs_types513\n_avs_registry513=_avs_types513.ModuleType("avs_registry513")\n_avs_registry513.__dict__.update(globals())\nexec(compile('+json.dumps((A/'comfy_registry485.py').read_text())+',"avs_registry513","exec"),_avs_registry513.__dict__)\n'+'\n'.join((A/n).read_text() for n in ('comfy_mobile493.py','comfy_native494.py','comfy_native495.py','comfy_model_store509.py','comfy_manager_commands518.py','comfy_gpu527.py','comfy_backend507.py'))
  ios_source=source+'\n'+(A/'comfy_ios_identity521.py').read_text()+'\n'+(A/'comfy_ios_session521.py').read_text()
  self.assertLess(len(ios_source.encode()),200000)
  for src in (source,ios_source):
   ns={};exec(compile(src,'combined524','exec'),ns);ns['bundled_sites492']=lambda:[self.f.f.site];ns['target494']=lambda:mf.native.ANDROID
   response=json.loads(ns['dispatch'](json.dumps(dict(self.req,op='mobile_closure_plan495'))));self.assertTrue(response['ok'],response);self.assertEqual(response['recipe'],c.plan495(self.req))
 def test_unapproved_and_wrong_mode(self):
  row=self.apply();req=self.request(row);p=self.base/'private';p.mkdir()
  with self.assertRaisesRegex(ValueError,'approval'):b.snapshot_nodes513(dict(req,registry_approved513=False),p)
  for invalid in (dict(req,manager_registry524=False),dict(req,manager515=False),dict(req,registry513=False)):
   with self.assertRaises(ValueError):m.context493(invalid)
  with self.assertRaisesRegex(ValueError,'isolated Manager'):b.run_server507(p,dict(req,shared_models509=True),p,p,p,['demo'])
  with self.assertRaisesRegex(ValueError,'approval'):ios.i.run_ios_server521(p,dict(req,registry_approved513=False),p,p,p,None,['demo'])
 def test_combined_conflict_blocks(self):
  self.stage_node('2.0.0','torch>=99')
  with self.assertRaisesRegex(ValueError,'conflict'):c.plan495(self.req)
 def test_ios_dependency_set(self):
  row=self.apply(True);req=dict(self.request(row),ios_session521=True);env=m.default_environment()
  with patch.object(m,'default_environment',return_value=env),patch.object(c,'target494',return_value=mf.native.IOS),patch.object(b.sys,'platform','ios'),patch.object(b,'bundled_sites492',return_value=[self.f.f.site]):
   _,_,_,_,site,issues=b.inputs507(req);self.assertEqual(issues,[]);self.assertTrue((site/'addon/__init__.py').exists())
 def live(self,is_ios):
  row=self.apply(is_ios);req=self.request(row)
  if is_ios:req['ios_session521']=True
  env=m.default_environment()
  with patch.object(m,'default_environment',return_value=env),patch.object(c,'target494',return_value=mf.native.IOS if is_ios else mf.native.ANDROID),patch.object(b.sys,'platform','ios' if is_ios else 'android'):
   site,_=b.registry_closure514(req)
  p=self.base/'live524';p.mkdir();tree=p/'upstream';tree.mkdir();static=p/'frontend';static.mkdir();data=p/'data';data.mkdir()
  copy=b.snapshot_dependencies514(req,site,p);names=b.snapshot_nodes513(req,data);self.assertEqual(names,['demo'])
  source=(ios.MAIN if is_ios else mf.session.MAIN).replace('a=p.parse_args()',"p.add_argument('--enable-manager',action='store_true');p.add_argument('--whitelist-custom-nodes',nargs='+');a=p.parse_args()\nimport comfyui_manager,runpy\nfrom pathlib import Path\nassert a.enable_manager and a.whitelist_custom_nodes==['demo']\nassert comfyui_manager.VERSION=='4.2.2'\nloaded=runpy.run_path(str(Path(a.base_directory)/'custom_nodes/demo/__init__.py'))['NODE_CLASS_MAPPINGS']")
  source=source.replace("{'EmptyImage':{}}","{name:{} for name in loaded}").replace("{'EmptyImage':{'input':{}}}","{name:{} for name in loaded}")
  if is_ios:source=source.replace('threading.Thread(target=prompt_worker',"app.router.add_get('/v2/manager/version',lambda r:web.json_response({'version':comfyui_manager.VERSION}))\n threading.Thread(target=prompt_worker")
  else:source=source.replace('runner=web.AppRunner',"app.router.add_get('/v2/manager/version',lambda r:web.json_response({'version':comfyui_manager.VERSION}));runner=web.AppRunner")
  (tree/'main.py').write_text(source)
  code='''import sys,json;from pathlib import Path
sys.path[:0]=json.loads(sys.argv[1]);import comfy_backend507 as b;import comfy_ios_session521 as i;p=Path(sys.argv[2]);req=json.loads(sys.argv[3]);tree=p/'upstream';names=['demo']
if req.get('ios_session521'):
 r=i.run_ios_server521(p,req,tree,p/'frontend',p/'data',i.compile_main521((tree/'main.py').read_text(),str(tree/'main.py')),names);(p/'returned.json').write_text(json.dumps(r))
else:b.run_server507(p,req,tree,p/'frontend',p/'data',names)'''
  proc=subprocess.Popen([sys.executable,'-B','-c',code,json.dumps([str(A),str(A/'Packaging-E11c-25.0.zip'),str(copy)]),str(p),json.dumps(req)],stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)
  try:
   for _ in range(200):
    if (p/'result.json').exists():break
    if proc.poll() is not None:self.fail(proc.stderr.read().decode())
    time.sleep(.05)
   result=json.loads((p/'result.json').read_text());self.assertTrue(result['official_backend'],result);self.assertTrue(result['manager_verified515']);self.assertTrue(result['websocket_verified']);self.assertEqual(result['registry_sha513'],row['registry_sha513']);self.assertFalse(result['shared_models509'])
   opener=urllib.request.build_opener(urllib.request.ProxyHandler({}));url='http://127.0.0.1:'+str(result['port'])
   with opener.open(urllib.request.Request(url+'/object_info',headers={'X-AVS-Session':'a'*32}),timeout=4) as response:self.assertIn('Fixture524',json.load(response))
   if is_ios:
    (p/'stop521').write_text('a'*32);_,err=proc.communicate(timeout=15);self.assertEqual(proc.returncode,0,err.decode());self.assertTrue(json.loads((p/'returned.json').read_text())['worker_stopped'])
  finally:
   if proc.poll() is None:proc.terminate();proc.wait(timeout=5)
   proc.stderr.close()
 def test_live_android(self):self.live(False)
 def test_live_ios(self):self.live(True)
if __name__=='__main__':unittest.main(verbosity=2)
