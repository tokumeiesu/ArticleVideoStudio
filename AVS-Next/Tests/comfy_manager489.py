"""Official Manager requirements and trial boot: local fixtures, no third-party execution."""
import importlib.util,json,os,shutil,sys,unittest,zipfile
from pathlib import Path
from unittest.mock import patch
spec=importlib.util.spec_from_file_location('dependency_fixture484',Path(__file__).with_name('comfy_dependencies484.py'))
fixture=importlib.util.module_from_spec(spec);spec.loader.exec_module(fixture)
import comfy_dependencies484 as m
import comfy_backend483 as b

class ManagerTests(unittest.TestCase):
    def setUp(self):
        original=fixture.fixture.FrontendTests.make_source
        def source(f,commit):
            p=original(f,commit);a=p/'source.zip'
            with zipfile.ZipFile(a,'a') as z:z.writestr('ComfyUI-'+commit+'/manager_requirements.txt','# official\ncomfyui_manager==4.2.2 # pin\n')
            r=p/'receipt.json';v=json.loads(r.read_text());v.update(sha256=b.digest(a),bytes=a.stat().st_size);r.write_text(json.dumps(v));return p
        with patch.object(fixture.fixture.FrontendTests,'make_source',source):
            self.f=fixture.DependencyTests();self.f.setUp()
        self.addCleanup(self.f.doCleanups)
        self.f.add('comfyui-manager','4.2.2',deps=('manager-leaf>=1',));self.f.add('manager-leaf','1.0')
        self.req=dict(self.f.req,manager489=True);self.root=self.f.f.root;self.base=self.f.base;self.candidate=self.f.f.candidate
    def stage(self,**kw):return m.stage(self.root,self.base,dict(self.req,**kw))
    def test_separate_cache_and_exact_pin(self):
        normal=self.f.stage();self.f.add('comfyui-manager','5.0');manager=self.stage()
        self.assertNotEqual(normal['dependency_id'],manager['dependency_id']);self.assertEqual(manager['packages'],5)
        self.assertEqual(m.status(self.root,self.base,self.f.req)['dependency_id'],normal['dependency_id'])
        row=json.loads((self.candidate/'manager-dependencies489/ready.json').read_text())
        self.assertEqual(next(x['version'] for x in row['plan']['wheels']['packages'] if x['name']=='comfyui-manager'),'4.2.2')
        self.assertTrue(self.stage()['reused']);self.assertNotIn('comfyui_manager',sys.modules)
    def test_failed_update_preserves_both(self):
        normal=self.f.stage();old=self.stage();pointer=self.candidate/'manager-dependencies489/ready.json';before=pointer.read_bytes()
        self.f.add('comfyui-manager','4.2.2',actual_deps=('missing==1',))
        with self.assertRaises(ValueError):self.stage(force=True)
        self.assertEqual(pointer.read_bytes(),before);self.assertEqual(m.status(self.root,self.base,self.req)['dependency_id'],old['dependency_id']);self.assertEqual(m.status(self.root,self.base,self.f.req)['dependency_id'],normal['dependency_id'])
    def test_mode_and_identity_guard(self):
        normal=self.f.stage();manager=self.stage();scratch=self.base/'scratch';scratch.mkdir()
        with self.assertRaises(ValueError):m.launch_sites(self.root,self.base,dict(self.req,dependency_id=normal['dependency_id']),scratch)
        with self.assertRaises(ValueError):m.launch_sites(self.root,self.base,dict(self.f.req,dependency_id=manager['dependency_id']),scratch)
        with self.assertRaises(ValueError):self.stage(manager489='true')
        self.assertTrue((m.launch_sites(self.root,self.base,dict(self.req,dependency_id=manager['dependency_id']),scratch)[1]/'comfyui_manager/__init__.py').is_file())
    def test_requirements_tamper(self):
        self.stage();(self.candidate/'prepared480/tree/manager_requirements.txt').write_text('comfyui-manager==9.0')
        with self.assertRaises(ValueError):self.stage()
    def test_bad_requirements(self):
        tree=self.candidate/'prepared480/tree';p=tree/'manager_requirements.txt'
        for value in ('','other==1','comfyui-manager @ https://example.com/x.whl','-r other.txt'):
            p.write_text(value)
            with self.assertRaises(ValueError):m.manager_requirements489(self.candidate)
        p.unlink()
        with self.assertRaises(ValueError):m.manager_requirements489(self.candidate)
    def test_explicit_approval_before_launch(self):
        r=self.stage();scratch=self.base/'trial';scratch.mkdir();nonce='a'*32;(scratch/'avs-backend-heartbeat').write_text(nonce);cwd=Path.cwd()
        try:
            os.chdir(scratch)
            with patch.object(b.threading,'Thread'):
                with self.assertRaisesRegex(ValueError,'Manager requires explicit approval'):b.launch(self.root,self.base,dict(self.req,approved=True,dependency_id=r['dependency_id'],nonce=nonce))
                with self.assertRaisesRegex(ValueError,'Manager requires explicit approval'):b.launch(self.root,self.base,dict(self.req,approved=True,manager_approved489=True,registry_nodes486=[],dependency_id=r['dependency_id'],nonce=nonce))
        finally:os.chdir(cwd)
    def test_launch_arguments_and_private_data(self):
        try:from aiohttp.web import TCPSite
        except ImportError:self.skipTest('aiohttp not available')
        r=self.stage();scratch=self.base/'trial';scratch.mkdir();nonce='a'*32;(scratch/'avs-backend-heartbeat').write_text(nonce);cwd=Path.cwd();argv=sys.argv[:];path=sys.path[:];start=TCPSite.start;env=os.environ.copy();captured=[]
        try:
            os.chdir(scratch)
            with patch.object(b.threading,'Thread'),patch.object(b.runpy,'run_path',side_effect=lambda *a,**kw:captured.extend(sys.argv)):
                with self.assertRaisesRegex(RuntimeError,'backend exited'):b.launch(self.root,self.base,dict(self.req,approved=True,manager_approved489=True,dependency_id=r['dependency_id'],nonce=nonce))
            self.assertIn('--enable-manager',captured);self.assertIn('--disable-all-custom-nodes',captured);self.assertEqual(captured[captured.index('--base-directory')+1],str(self.base/'manager-sessions490'/nonce));self.assertTrue((self.base/'manager-sessions490'/nonce/'models').is_dir());self.assertFalse((self.base/'comfy-models-v1').exists())
        finally:
            os.chdir(cwd);sys.argv[:]=argv;sys.path[:]=path;TCPSite.start=start;os.environ.clear();os.environ.update(env)
if __name__=='__main__':unittest.main()
