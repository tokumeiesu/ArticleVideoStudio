"""Persistent per-node selection: actual wheel/ZIP staging and approved snapshots."""
import io,json,sys,unittest,zipfile,importlib.util
from pathlib import Path
from unittest.mock import patch
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python'
sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
import comfy_registry485 as r,comfy_mobile493 as m,comfy_backend507 as b

def load(name):
 spec=importlib.util.spec_from_file_location(name+'_517fixture',Path(__file__).with_name(name+'.py'));mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod);return mod
reg=load('comfy_mobile_registry513');mobile=load('comfy_registry_mobile512')
class Selection(unittest.TestCase):
 def setUp(self):
  self.f=reg.Combined();self.f.setUp();self.addCleanup(self.f.doCleanups);self.base=self.f.base
  self.bad=self.add_node('Broken','1.0.0','torch>=99');self.demo=self.f.node
 def add_node(self,n,v,requirement):
  buf=io.BytesIO()
  with zipfile.ZipFile(buf,'w') as z:z.writestr('__init__.py','NODE_CLASS_MAPPINGS={"Other":object}');z.writestr('requirements.txt',requirement+'\n')
  with patch.object(r,'fetch',side_effect=lambda url,host,limit,out:out.write(buf.getvalue())):
   return r.store_candidate488(r.pack_dir(r.root_dir(self.base),n),dict(id=n,version=v,url='https://cdn.comfy.org/demo.zip',requirements=[]),'cdn.comfy.org')
 def toggle(self,row,on):return r.selection517(self.base,dict(id=row['id'],version=row['version'],sha256=row['sha256'],enabled=on))
 def test_conflict_excluded_and_real_wheel_staging(self):
  with self.assertRaisesRegex(ValueError,'conflict'):self.f.apply()
  state=self.toggle(self.bad,False);self.assertEqual(state['disabled517'],['broken']);self.assertEqual(len(state['nodes']),2)
  result=self.f.apply();self.assertEqual(result['blockers'],[]);self.assertEqual(result['packages'],3)
  self.assertEqual(result['registry_sha513'],m.stable493(r.selected517(self.base)))
  self.assertTrue((self.f.f.candidate/'mobile-registry-dependencies513'/result['id']/'site/addon/__init__.py').is_file())
 def test_only_selected_snapshot(self):
  self.toggle(self.bad,False);result=self.f.apply();out=self.base/'session';out.mkdir()
  req=dict(self.f.req,op='mobile_backend_session508',registry_approved513=True,registry_sha513=result['registry_sha513'])
  self.assertEqual(b.snapshot_nodes513(req,out),['demo']);self.assertEqual([p.name for p in (out/'custom_nodes').iterdir()],['demo']);self.assertTrue((out/'custom_nodes/demo/__init__.py').is_file());self.assertTrue((r.root_dir(self.base)/'node-broken').is_dir())
 def test_reenable_invalidates_approved_set(self):
  self.toggle(self.bad,False);row=self.f.apply();self.toggle(self.bad,True);self.assertIsNone(m.status493(self.f.req)['id']);out=self.base/'session';out.mkdir()
  with self.assertRaisesRegex(ValueError,'changed'):b.snapshot_nodes513(dict(self.f.req,op='mobile_backend_session508',registry_approved513=True,registry_sha513=row['registry_sha513']),out)
 def test_disabled_update_persists_and_does_not_invalidate_active(self):
  self.toggle(self.bad,False);row=self.f.apply();new=self.add_node('broken','2.0.0','torch>=100');self.assertEqual(r.disabled517(self.base),['broken']);self.assertEqual(m.status493(self.f.req),row);self.assertEqual(len(r.candidates(self.base)),2)
  with self.assertRaisesRegex(ValueError,'changed'):self.toggle(self.bad,True)
  self.toggle(new,True);self.assertEqual(len(r.selected517(self.base)),2)
 def test_all_disabled_refuses_registry_launch(self):
  self.toggle(self.bad,False);self.toggle(self.demo,False);self.assertEqual(r.selected517(self.base),[])
  with self.assertRaisesRegex(ValueError,'no Registry candidates'):m.context493(self.f.req)
  self.assertEqual(len(r.candidates(self.base)),2)
 def test_invalid_state_and_link_fail_closed(self):
  path=self.base/'comfy-registry-selection517.json';path.write_text('{"schema":1,"disabled":["bad","bad"]}')
  with self.assertRaises(ValueError):r.selected517(self.base)
  path.unlink();target=self.base/'unrelated';target.write_text('{}');path.symlink_to(target)
  with self.assertRaises(ValueError):self.toggle(self.bad,False)
  self.assertEqual(target.read_text(),'{}')
 def test_invalid_selection_and_atomic_preservation(self):
  self.toggle(self.bad,False);path=self.base/'comfy-registry-selection517.json';old=path.read_bytes()
  for changes in ({'enabled':1},{'sha256':'0'*64},{'id':'unknown'}):
   with self.assertRaises(ValueError):r.selection517(self.base,dict(dict(id=self.bad['id'],version=self.bad['version'],sha256=self.bad['sha256'],enabled=True),**changes))
  with patch.object(r,'atomic_write',side_effect=OSError('full')):
   with self.assertRaises(OSError):self.toggle(self.bad,True)
  self.assertEqual(path.read_bytes(),old)
 def test_mobile_transport_fresh_globals_and_workflow(self):
  f=mobile.MobileRegistry();f.setUp();self.addCleanup(f.doCleanups)
  row=f.drive('comfy_registry_stage485',id='demo');before=len(f.calls)
  value=f.drive('comfy_registry_selection517',id='demo',version=row['version'],sha256=row['sha256'],enabled=False);self.assertEqual(value['disabled517'],['demo']);self.assertEqual(len(f.calls),before)
  self.assertEqual(f.drive('comfy_registry_list485')['disabled517'],['demo'])
  plan=f.drive('comfy_registry_workflow_plan487',workflow={'nodes':[{'type':'Foo','properties':{'cnr_id':'demo','ver':row['version']}}]});self.assertEqual(plan['packs'][0]['state'],'disabled')
  f.drive('comfy_registry_selection517',id='demo',version=row['version'],sha256=row['sha256'],enabled=True);self.assertEqual(f.drive('comfy_registry_list485')['disabled517'],[])
class NativeSelection(unittest.TestCase):
 @classmethod
 def setUpClass(cls):
  cls.mod=load('comfy_registry_native514');cls.mod.Mixed.setUpClass();cls.addClassCleanup(cls.mod.Mixed.doClassCleanups)
 def test_native_closure_selected_snapshot(self):
  f=self.mod.Mixed();f.setUp();self.addCleanup(f.doCleanups)
  base=f.f.base;demo=r.candidates(base)[0];buf=io.BytesIO()
  with zipfile.ZipFile(buf,'w') as z:z.writestr('__init__.py','raise RuntimeError("must not execute")');z.writestr('requirements.txt','torch>=99\n')
  with patch.object(r,'fetch',side_effect=lambda url,host,limit,out:out.write(buf.getvalue())):
   bad=r.store_candidate488(r.pack_dir(r.root_dir(base),'other'),dict(id='other',version='1.0.0',url='https://cdn.comfy.org/demo.zip',requirements=[]),'cdn.comfy.org')
  r.selection517(base,dict(id=bad['id'],version=bad['version'],sha256=bad['sha256'],enabled=False))
  row=f.apply();self.assertEqual(row['blockers'],[]);self.assertTrue(row['registry_native514']);self.assertEqual(row['registry_sha513'],m.stable493([demo]))
  req=dict(f.approval(row),registry_approved513=True,op='mobile_backend_session508');site,_=b.registry_closure514(req);self.assertTrue((site/'addon/native.so').is_file());out=base/'session';out.mkdir();self.assertEqual(b.snapshot_nodes513(req,out),['demo'])
  r.selection517(base,dict(id=bad['id'],version=bad['version'],sha256=bad['sha256'],enabled=True))
  with self.assertRaisesRegex(ValueError,'changed'):b.registry_closure514(req)
if __name__=='__main__':unittest.main(verbosity=2)
