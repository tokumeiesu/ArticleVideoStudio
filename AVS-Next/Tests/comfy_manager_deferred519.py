"""Deferred Manager pip requests -> approved native closure, using real fixture wheels."""
import json, subprocess, sys, unittest, shutil, os
from pathlib import Path
from unittest.mock import patch
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python';sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
import comfy_manager_mobile515 as fixture
import comfy_manager_commands518 as commands
import comfy_registry_mobile512 as bridge
import comfy_source480 as source
import comfy_native495 as closure
import comfy_backend507 as backend

class Deferred(unittest.TestCase):
 def setUp(self):
  cls=fixture.f.f.FrontendTests;original=cls.make_source
  def relocate(obj,commit):
   dest=obj.root.parent/'ai-runtime'/obj.root.name;dest.parent.mkdir();obj.root.rename(dest);obj.root=dest
   return original(obj,commit)
  with patch.object(cls,'make_source',relocate):
   self.f=fixture.ManagerMobile();self.f.setUp()
  self.addCleanup(self.f.doCleanups)
  self.root=self.f.root;self.base=self.root.parent;self.candidate=self.f.candidate
  self.session=self.base/'comfy-mobile-backend507/session-deferred';(self.session/'data').mkdir(parents=True)
  self.stage=self.base/'.registry512-test';self.stage.mkdir()
  self.identity={k:self.f.req[k] for k in ('commit','source_sha256','wheel_sha256')}
  self.result=dict(self.identity,official_backend=True,manager515=True,manager_verified515=True,persistent=True,http_verified=True,websocket_verified=True,shared_models509=False,nonce='a'*32)
  (self.session/'result.json').write_text(json.dumps(self.result));self.queue=self.session/'pip-requests519.json';self.approved=self.candidate/'manager-approved519.json'
 def call(self,*args):
  restore=commands.install_manager518(self.session,[self.f.f.site],deferred=True)
  try:return subprocess.run([sys.executable,'-m','pip',*args],cwd=self.session,capture_output=True,text=True)
  finally:restore()
 def request(self,op,**kw):
  req=dict(self.identity,root=str(self.root),transport_stage=self.stage.name,op='comfy_registry_manager_pip_'+op+'519',**kw)
  return bridge.run512(req)['result']
 def approve(self):
  p=self.request('plan');return self.request('apply',session=p['session'],requirements=p['requirements'],approved=True)
 def test_real_subprocess_deferred_and_dedup(self):
  for _ in range(2):
   r=self.call('install','managerleaf>=1');self.assertEqual(r.returncode,1);self.assertIn('saved for approval',r.stderr)
  self.assertEqual(source.manager_read519(self.queue),['managerleaf>=1']);self.assertFalse(self.approved.exists());self.assertFalse((self.f.f.site/'managerleaf').exists())
 def test_reject_unsupported_and_satisfied(self):
  self.assertEqual(self.call('install','torch==2.5').returncode,0)
  for args in [('install','--upgrade','torch'),('install','demo @ https://example.org/a.whl'),('uninstall','torch')]:self.assertNotEqual(self.call(*args).returncode,0)
  self.assertFalse(self.queue.exists())
 def test_actual_closure_stage_and_next_call(self):
  old=self.f.apply();self.assertEqual(self.call('install','managerleaf>=1').returncode,1)
  # managerleaf is already part of the official closure; use a genuinely new fixture wheel.
  self.f.f.make('addon','1.0');self.f.req['catalog']['addon']=['1.0'];shutil.copy2(next(self.f.f.stage.glob('addon-*.whl')),self.f.stage)
  self.assertEqual(self.call('install','addon==1.0').returncode,1);self.approve()
  self.assertIsNone(closure.status495(self.f.req)['id']);new=self.f.apply();self.assertNotEqual(old['id'],new['id']);self.assertFalse(new['blockers'])
  site,_=backend.registry_closure514(self.f.approval(new));self.assertTrue((site/'addon-1.0.dist-info/METADATA').exists())
  restore=commands.install_manager518(self.session,[site,self.f.f.site],deferred=True)
  try:self.assertEqual(subprocess.run([sys.executable,'-m','pip','install','addon==1.0'],cwd=self.session,capture_output=True).returncode,0)
  finally:restore()
  self.assertEqual(self.request('plan')['requirements'],[])
 def test_stale_or_unapproved_request(self):
  self.call('install','addon');plan=self.request('plan');self.call('install','another')
  with self.assertRaises(ValueError):self.request('apply',session=plan['session'],requirements=plan['requirements'],approved=True)
  with self.assertRaises(ValueError):self.request('apply',session=plan['session'],requirements=['addon','another'],approved=False)
  self.assertFalse(self.approved.exists())
 def test_reset_and_old_cache_reuse(self):
  old=self.f.apply();self.call('install','missingpackage');self.approve();self.assertIsNone(closure.status495(self.f.req)['id']);self.request('reset',requirements=['missingpackage'],approved=True)
  self.assertEqual(closure.status495(self.f.req),old)
 def test_unverified_session_or_source(self):
  self.call('install','addon');(self.session/'result.json').write_text(json.dumps(dict(self.result,manager_verified515=False)))
  self.assertIsNone(self.request('plan')['session'])
  with self.assertRaises(ValueError):self.request('apply',session=self.session.name,requirements=['addon'],approved=True)
 def test_link_and_corruption(self):
  outside=self.base/'outside';outside.write_text('untouched');self.queue.symlink_to(outside)
  self.assertNotEqual(self.call('install','addon').returncode,0);self.assertEqual(outside.read_text(),'untouched')
  with self.assertRaises(ValueError):self.request('plan')
 def test_atomic_failure_keeps_old(self):
  source.manager_write519(self.queue,['addon']);
  with patch.object(source.os,'replace',side_effect=OSError('disk error')):
   with self.assertRaises(OSError):source.manager_write519(self.queue,['another'])
  self.assertEqual(source.manager_read519(self.queue),['addon'])
 def test_combined_mobile_registry(self):
  self.call('install','addon');src='\n'.join((A/n).read_text() for n in ('comfy_source480.py','comfy_registry485.py','comfy_registry_mobile512.py'));ns={};exec(compile(src,'bundle519','exec'),ns)
  req=dict(self.identity,root=str(self.root),transport_stage=self.stage.name,op='comfy_registry_manager_pip_plan519');r=json.loads(ns['dispatch'](json.dumps(req)));self.assertTrue(r['ok'],r);self.assertEqual(r['recipe']['result']['requirements'],['addon'])
if __name__=='__main__':unittest.main(verbosity=2)
