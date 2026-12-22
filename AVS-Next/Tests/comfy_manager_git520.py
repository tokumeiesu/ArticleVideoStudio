"""Host Git fixture comparisons and real archive acquisition via deferred requests."""
import json, os, subprocess, sys, tempfile, unittest, shutil, importlib.util
from pathlib import Path
A=Path(__file__).resolve().parents[1]/'Flutter/assets/embedded_python'
sys.path[:0]=[str(A),str(A/'Packaging-E11c-25.0.zip')]
import comfy_manager_commands518 as c
from comfy_source480 import manager_git_read520
spec=importlib.util.spec_from_file_location('handoff_fixture520',Path(__file__).with_name('comfy_manager_handoff516.py'));h=importlib.util.module_from_spec(spec);spec.loader.exec_module(h)

class GitCommands(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=Path(self.tmp.name).resolve();self.custom=self.root/'data/custom_nodes';self.custom.mkdir(parents=True)
 def install(self):
  restore=c.install_manager518(self.root,deferred=True);self.addCleanup(restore)
 def call(self,*args,cwd=None):return subprocess.run(['git',*args],cwd=cwd or self.custom,capture_output=True,text=True)
 def test_real_git_refs(self):
  if not shutil.which('git'):self.skipTest('host Git fixture unavailable')
  p=self.custom/'demo';p.mkdir();subprocess.run(['git','init','-b','test/branch',str(p)],check=True,capture_output=True)
  def host(*args):return subprocess.check_output(['git','-C',str(p),*args],text=True)
  host('config','user.email','test@example.invalid');host('config','user.name','fixture');host('remote','add','origin','https://github.com/Owner/Demo.git');host('commit','--allow-empty','-m','fixture');host('pack-refs','--all')
  expected={tuple(x):host(*x) for x in (['rev-parse','HEAD'],['branch','--show-current'],['remote','get-url','origin'],['config','--get','remote.origin.url'],['symbolic-ref','--short','HEAD'])}
  self.install()
  for args,out in expected.items():
   r=self.call('-C',str(p),*args);self.assertEqual((r.returncode,r.stdout),(0,out),r.stderr)
 def test_deferred_clone(self):
  self.install();r=self.call('clone','--depth','1','--single-branch','https://github.com/Owner/Demo.git',str(self.custom/'demo'));self.assertEqual(r.returncode,1);self.assertIn('clone not performed',r.stderr);self.assertFalse((self.custom/'demo').exists())
  self.call('clone','https://github.com/owner/demo');self.assertEqual(manager_git_read520(self.root/'git-requests520.json'),['owner/demo'])
 def test_reject_invalid_options_and_destinations(self):
  self.install()
  for args in [('clone','https://example.org/owner/demo'),('clone','https://github.com/owner/demo','../escape'),('clone','--branch','branch','https://github.com/owner/demo'),('clone','--depth','2','https://github.com/owner/demo'),('clone','https://github.com/owner/demo?token=secret'),('clone','https://github.com/owner/demo',str(self.root/'outside')),('pull',),('--version',)]:
   self.assertNotEqual(self.call(*args).returncode,0,args)
  self.assertFalse((self.root/'git-requests520.json').exists())
 def test_link_and_detached_head(self):
  p=self.custom/'demo';g=p/'.git';g.mkdir(parents=True);(g/'HEAD').write_text('a'*40+'\n');self.install();self.assertEqual(self.call('rev-parse','HEAD',cwd=p).stdout,'a'*40+'\n');self.assertEqual(self.call('branch','--show-current',cwd=p).stdout,'');self.assertNotEqual(self.call('symbolic-ref','--short','HEAD',cwd=p).returncode,0)
  (g/'HEAD').unlink();target=self.root/'outside';target.write_text('b'*40);(g/'HEAD').symlink_to(target);self.assertNotEqual(self.call('rev-parse','HEAD',cwd=p).returncode,0)
 def test_linked_receipt(self):
  p=self.root/'outside';p.write_text('{}');(self.root/'git-requests520.json').symlink_to(p);self.install();self.assertNotEqual(self.call('clone','https://github.com/owner/demo').returncode,0);self.assertEqual(p.read_text(),'{}')

class DeferredHandoff(unittest.TestCase):
 def setUp(self):
  self.h=h.ManagerHandoff();self.h.setUp();self.addCleanup(self.h.doCleanups);self.p=self.h.session;self.custom=self.p/'data/custom_nodes';self.custom.mkdir()
  restore=c.install_manager518(self.p,deferred=True)
  try:
   r=subprocess.run(['git','clone','https://github.com/Owner/Demo'],cwd=self.custom,capture_output=True,text=True);self.assertEqual(r.returncode,1);self.assertIn('saved',r.stderr)
  finally:restore()
 def test_actual_archive_handoff(self):
  row=self.h.plan()['nodes'][0];self.assertTrue(row['deferred520']);self.assertEqual(row['version'],h.f.SHA);self.assertEqual(row['state'],'missing');self.assertFalse((self.custom/'demo').exists())
  result=self.h.item('node',row);self.assertFalse(result['executed']);self.assertEqual(result['item']['version'],h.f.SHA);self.assertEqual(self.h.plan()['nodes'][0]['state'],'cached')
 def test_unapproved_and_moving_default(self):
  row=self.h.plan()['nodes'][0]
  with self.assertRaises(ValueError):self.h.item('node',row,approved=False)
  fixture=self.h.f.fixture;self.h.f.fixture=lambda url:{'sha':'b'*40} if '/commits/' in url else fixture(url)
  with self.assertRaises(ValueError):self.h.item('node',row)
  self.assertNotIn('https://codeload.github.com/owner/demo/zip/'+h.f.SHA,self.h.f.calls)
 def test_existing_repo_prevents_duplicate(self):
  self.h.github();rows=self.h.plan()['nodes'];self.assertEqual(len(rows),1);self.assertNotIn('deferred520',rows[0])
 def test_failed_resolution_visible(self):
  self.h.f.fixture=lambda url:OSError('offline');r=self.h.plan();self.assertEqual(r['nodes'],[]);self.assertIn('offline',r['skipped'][0]['reason'])
 def test_unverified_session(self):
  (self.p/'result.json').unlink();self.assertIsNone(self.h.plan()['session'])

if __name__=='__main__':unittest.main(verbosity=2)
