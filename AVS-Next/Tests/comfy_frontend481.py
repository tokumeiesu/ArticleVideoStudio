import hashlib,json,stat,sys,tempfile,unittest,zipfile,subprocess,shlex,shutil
from pathlib import Path
BASE=Path(__file__).resolve().parents[1];ASSETS=BASE/'Flutter/assets/embedded_python'
sys.path[:0]=[str(ASSETS),str(ASSETS/'Packaging-E11c-25.0.zip')]
import comfy_frontend481 as m
import comfy_source480 as source
from comfy_source480 import digest
class FrontendTests(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=Path(self.tmp.name)/'comfy-upstream-v1';self.root.mkdir();self.commit='a'*40;self.candidate=self.make_source(self.commit);self.stage=self.candidate/'.frontend-download-test';self.stage.mkdir();self.name='comfyui_frontend_package-1.99.0-py3-none-any.whl'
 def make_source(self,commit):
  p=self.root/commit;p.mkdir();a=p/'source.zip'
  with zipfile.ZipFile(a,'w') as z:
   for n,v in {'main.py':'raise Exception("never execute")','nodes.py':'pass','comfy/model_management.py':'pass','requirements.txt':'comfyui-frontend-package==1.99.0\ntorch>=2\nfuture[extra]>=2; python_version >= "3.0"\nunknown; python_version < "2.0"\n'}.items():z.writestr('ComfyUI-'+commit+'/'+n,v)
  (p/'receipt.json').write_text(json.dumps(dict(schema=1,commit=commit,executed=False,sha256=digest(a),bytes=a.stat().st_size)));return p
 def wheel(self,extra=(),metadata='Name: comfyui-frontend-package\nVersion: 1.99.0\nRequires-Python: >=3.9\n',index=True):
  p=self.stage/self.name
  with zipfile.ZipFile(p,'w') as z:
   if index:z.writestr(m.PREFIX+'index.html','<script src="assets/a.js"></script>')
   z.writestr(m.PREFIX+'assets/a.js','throw new Error("must not execute")')
   z.writestr('comfyui_frontend_package/__init__.py','raise Exception("never import")')
   z.writestr('comfyui_frontend_package-1.99.0.dist-info/METADATA',metadata)
   for n,v in extra:z.writestr(n,v)
  return p
 def install(self,p,sha=None):return m.install_frontend(self.root,self.commit,self.stage.name,self.name,sha or digest(p),p.stat().st_size)
 def test_plan_markers_extras(self):
  r=m.plan(self.root,self.commit);self.assertEqual(r['frontend_version'],'1.99.0');self.assertFalse(r['runtime_ready']);rows=r['requirements'];self.assertEqual(rows[2]['extras'],['extra']);self.assertEqual(rows[3]['state'],'inactive');self.assertEqual(rows[1]['state'],'unresolved')
 def test_future_syntax_and_conflict(self):
  r=m.dependency_plan(['comfyui-frontend-package==1.0','comfyui-frontend-package==2.0','-r other.txt','x @ https://example.com/x.whl']);self.assertIsNone(r['frontend_version']);self.assertEqual(r['requirements'][2]['state'],'unsupported-syntax');self.assertEqual(r['requirements'][3]['state'],'unsupported-direct-url')
 def test_inactive_pin(self):
  self.assertEqual(m.dependency_plan(['comfyui-frontend-package==1.0; python_version < "2"','comfyui-frontend-package==2.0'])['frontend_version'],'2.0')
 def test_stage_reuse_static_only(self):
  p=self.wheel();r=self.install(p);self.assertEqual(r['files'],2);self.assertFalse(r['executed']);self.assertTrue(self.install(p)['reused']);self.assertTrue(m.plan(self.root,self.commit)['frontend']);dest=self.candidate/'frontend481';self.assertFalse((dest/'__init__.py').exists());self.assertEqual((dest/'static/assets/a.js').read_text(),'throw new Error("must not execute")')
 def test_bad_hash(self):
  p=self.wheel();self.assertRaises(ValueError,self.install,p,'0'*64);self.assertFalse((self.candidate/'frontend481').exists())
 def test_bad_paths(self):
  for extra in [(m.PREFIX+'../x','x'),(m.PREFIX+'assets/A.js','x')]:
   self.assertRaises(ValueError,self.install,self.wheel([extra]));self.assertFalse((self.candidate/'frontend481').exists())
 def test_symlink(self):
  i=zipfile.ZipInfo(m.PREFIX+'link');i.create_system=3;i.external_attr=(stat.S_IFLNK|0o777)<<16;self.assertRaises(ValueError,self.install,self.wheel([(i,'../x')]))
 def test_wrong_metadata_and_missing_index(self):
  self.assertRaises(ValueError,self.install,self.wheel(metadata='Name: other\nVersion: 1.99.0\n'));self.assertRaises(ValueError,self.install,self.wheel(index=False));self.assertFalse((self.candidate/'frontend481').exists())
 def test_requires_python(self):
  self.assertRaises(ValueError,self.install,self.wheel(metadata='Name: comfyui-frontend-package\nVersion: 1.99.0\nRequires-Python: <2\n'))
 def test_tamper_preserved(self):
  p=self.wheel();self.install(p);f=self.candidate/'frontend481/static/index.html';f.write_text('modified');self.assertRaises(ValueError,m.plan,self.root,self.commit);self.assertEqual(f.read_text(),'modified')
 def test_new_failure_preserves_old(self):
  self.install(self.wheel());old=self.commit;self.commit='b'*40;self.candidate=self.make_source(self.commit);self.stage=self.candidate/'.frontend-download-test';self.stage.mkdir();self.assertRaises(ValueError,self.install,self.wheel(index=False));self.assertTrue(m.plan(self.root,old)['frontend'])
 def test_dispatch_paths(self):
  import dependency_setup
  old=sys.path[:];sys.path[0]=str(self.root.parent/'private-python-v1/installed/lib/python3.13')
  try:
   r=json.loads(dependency_setup.dispatch(json.dumps(dict(op='comfy_frontend_plan481',commit=self.commit))));self.assertTrue(r['ok'],r);self.assertEqual(r['frontend_version'],'1.99.0')
  finally:sys.path[:]=old
 def test_mobile_combined_source(self):
  # Same trusted concatenation used by the Flutter mobile bridge.
  ns={};exec((ASSETS/'comfy_source480.py').read_text()+'\n'+(ASSETS/'comfy_frontend481.py').read_text(),ns);r=json.loads(ns['dispatch'](json.dumps(dict(op='comfy_frontend_plan481',root=str(self.root),commit=self.commit))));self.assertTrue(r['ok'],r)
  p=self.wheel();r=json.loads(ns['dispatch'](json.dumps(dict(op='comfy_frontend_stage481',root=str(self.root),commit=self.commit,stage=self.stage.name,filename=self.name,sha256=digest(p),size=p.stat().st_size))));self.assertTrue(r['ok'],r);self.assertEqual(r['recipe']['files'],2)
if __name__=='__main__':unittest.main()
