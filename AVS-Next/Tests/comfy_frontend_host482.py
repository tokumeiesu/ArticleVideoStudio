import json,sys,unittest,importlib.util
from pathlib import Path
spec=importlib.util.spec_from_file_location('frontend481_test_fixture',Path(__file__).with_name('comfy_frontend481.py'))
fixture=importlib.util.module_from_spec(spec);spec.loader.exec_module(fixture)
FrontendTests,m,ASSETS=fixture.FrontendTests,fixture.m,fixture.ASSETS

class HostManifestTests(FrontendTests):
 def test_verified_manifest(self):
  self.install(self.wheel());r=m.serve_manifest482(self.root,self.commit)
  self.assertEqual(set(r['assets']),{'index.html','assets/a.js'});self.assertFalse(r['executed']);self.assertFalse(r['runtime_ready'])
  self.assertEqual(r['assets']['index.html'],m.digest(self.candidate/'frontend481/static/index.html'))
 def test_missing_frontend_refused(self):
  with self.assertRaises(ValueError):m.serve_manifest482(self.root,self.commit)
 def test_tamper_refused(self):
  self.install(self.wheel());(self.candidate/'frontend481/static/assets/a.js').write_text('modified')
  with self.assertRaises(ValueError):m.serve_manifest482(self.root,self.commit)
 def test_extra_file_refused(self):
  self.install(self.wheel());(self.candidate/'frontend481/static/private.txt').write_text('private')
  with self.assertRaises(ValueError):m.serve_manifest482(self.root,self.commit)
 def test_source_tamper_refused(self):
  self.install(self.wheel());(self.candidate/'prepared480/tree/main.py').write_text('pass')
  with self.assertRaises(ValueError):m.serve_manifest482(self.root,self.commit)
 def test_wrong_commit_refused(self):
  self.install(self.wheel())
  for commit in ('../other','b'*40):
   with self.assertRaises(ValueError):m.serve_manifest482(self.root,commit)
 def test_private_dispatch(self):
  import dependency_setup
  self.install(self.wheel());old=sys.path[:];sys.path[0]=str(self.root.parent/'private-python-v1/installed/lib/python3.13')
  try:
   r=json.loads(dependency_setup.dispatch(json.dumps(dict(op='comfy_frontend_serve482',commit=self.commit))));self.assertTrue(r['ok'],r);self.assertIn('index.html',r['assets']);self.assertFalse(r['runtime_ready'])
  finally:sys.path[:]=old
 def test_bundled_dispatch(self):
  self.install(self.wheel());ns={};exec((ASSETS/'comfy_source480.py').read_text()+'\n'+(ASSETS/'comfy_frontend481.py').read_text(),ns)
  r=json.loads(ns['dispatch'](json.dumps(dict(op='comfy_frontend_serve482',root=str(self.root),commit=self.commit))));self.assertTrue(r['ok'],r);self.assertIn('index.html',r['recipe']['assets']);self.assertFalse(r['recipe']['runtime_ready'])

if __name__=='__main__':
 # Run only the new cases here; inherited fixtures and previous cases are run separately.
 suite=unittest.TestSuite(HostManifestTests(n) for n in HostManifestTests.__dict__ if n.startswith('test_'))
 result=unittest.TextTestRunner(verbosity=2).run(suite);sys.exit(not result.wasSuccessful())
