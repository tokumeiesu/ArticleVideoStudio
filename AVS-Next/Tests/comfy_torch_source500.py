"""Source fallback orchestration and real ELF wheel validation; upstream build mocked."""
import os,sys,subprocess,tempfile,unittest,zipfile
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
import comfy_torch_acquire499 as f
import torch_source500 as s
import torch_acquire499 as a

class SourceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        f.AcquireTests.setUpClass();cls.addClassCleanup(f.AcquireTests.doClassCleanups)
    def setUp(self):
        self.fx=f.AcquireTests();self.fx.setUp();self.addCleanup(self.fx.doCleanups);self.commit='a'*40
    def test_local_wheel_closure_and_bundle(self):
        x=self.fx;x.wheel(deps=['helper>=1']);x.wheel('helper','1.0','py3-none-any');local=next(x.root.glob('torch-*.whl'))
        lock=a.acquire(x.cache,f.ASSETS,fetch=x.fetch,transfer=x.transfer,local_torch=local)
        self.assertNotIn(('torch',None),x.calls);self.assertEqual(len(x.transfers),1)
        r=f.B.stage(lock,x.archive,f.ASSETS);self.assertFalse(r['runtime_ready'])
        with zipfile.ZipFile(x.archive) as z:self.assertIn(f.B.PREFIX+'site/torch/lib/libtorch_cpu.so',z.namelist())
    def test_prepare_source_report_and_real_assembly(self):
        x=self.fx;x.wheel();wheel=next(x.root.glob('*.whl'))
        ctx=SimpleNamespace(source=f.fixture.ROOT)
        def acquirer(cache,assets,**kw):return a.acquire(cache,assets,fetch=x.fetch,transfer=x.transfer,**kw)
        r=s.prepare(ctx,x.archive,self.commit,cache=x.cache,acquirer=acquirer,builder=lambda commit,work:(wheel,{'commit':commit,'device_tested':False}))
        self.assertEqual(r['source_build']['commit'],self.commit);self.assertFalse(r['runtime_ready']);self.assertEqual(x.transfers,[])
    def test_required_source_failure(self):
        with patch.dict(os.environ,{s.COMMIT_ENV:self.commit,a.MODE_ENV:'1',f.B.LOCK_ENV:''}),patch.object(a,'acquire',side_effect=a.Unavailable('missing')),patch.object(s,'prepare',side_effect=RuntimeError('builder missing')):
            with self.assertRaisesRegex(RuntimeError,'required but unavailable'):a.prepare(SimpleNamespace(source=self.fx.source),self.fx.archive)
    def test_bad_local_platform(self):
        x=self.fx;x.wheel(tag='cp314-cp314-manylinux_2_28_aarch64')
        with self.assertRaisesRegex(ValueError,'not Android'):a.resolve(f.ASSETS,x.fetch,local_torch=next(x.root.glob('*.whl')))
    def test_local_metadata_mismatch(self):
        x=self.fx;x.wheel();p=next(x.root.glob('*.whl'))
        with zipfile.ZipFile(p,'w') as z:z.writestr('torch-2.5.dist-info/METADATA','Name: wrong\nVersion: 2.5\n')
        with self.assertRaisesRegex(ValueError,'identity mismatch'):a.resolve(f.ASSETS,x.fetch,local_torch=p)
    def test_no_approval_no_build(self):
        with patch.dict(os.environ,{s.COMMIT_ENV:'',a.MODE_ENV:'auto',f.B.LOCK_ENV:''}),patch.object(a,'acquire',side_effect=a.Unavailable('missing')),patch.object(s,'prepare') as p:
            self.assertIsNone(a.prepare(SimpleNamespace(source=self.fx.source),self.fx.archive));p.assert_not_called()
    def test_commit_fallback(self):
        with patch.dict(os.environ,{s.COMMIT_ENV:self.commit,a.MODE_ENV:'auto',f.B.LOCK_ENV:''}),patch.object(a,'acquire',side_effect=a.Unavailable('missing')),patch.object(s,'prepare',return_value={'source_build':{'commit':self.commit}}) as p:
            self.assertEqual(a.prepare(SimpleNamespace(source=self.fx.source),self.fx.archive)['source_build']['commit'],self.commit);self.assertEqual(p.call_args.args[2],self.commit)
    def test_invalid_commit(self):
        with patch.dict(os.environ,{s.COMMIT_ENV:'main'}),self.assertRaisesRegex(ValueError,'commit SHA'):s.approved_commit()
    def test_source_not_used_for_integrity_errors(self):
        with patch.dict(os.environ,{s.COMMIT_ENV:self.commit,a.MODE_ENV:'auto',f.B.LOCK_ENV:''}),patch.object(a,'acquire',side_effect=ValueError('hash mismatch')),patch.object(s,'prepare') as p:
            self.assertIsNone(a.prepare(SimpleNamespace(source=self.fx.source),self.fx.archive));p.assert_not_called()
    def test_source_failure_preserves_archive(self):
        before=self.fx.archive.read_bytes()
        with patch.dict(os.environ,{s.COMMIT_ENV:self.commit,a.MODE_ENV:'auto',f.B.LOCK_ENV:''}),patch.object(a,'acquire',side_effect=a.Unavailable('missing')),patch.object(s,'prepare',side_effect=subprocess.CalledProcessError(1,['build'])):
            self.assertIsNone(a.prepare(SimpleNamespace(source=self.fx.source),self.fx.archive))
        self.assertEqual(before,self.fx.archive.read_bytes())
    def test_build_command_and_checkout(self):
        calls=[];root=self.fx.root/'build';root.mkdir()
        def runner(args,**kw):
            calls.append(args);self.assertTrue(kw['check']);self.assertEqual(kw['env']['CIBW_BUILD'],'cp314-android_arm64_v8a')
            if 'rev-parse' in args:return SimpleNamespace(stdout=self.commit+'\n')
            if 'status' in args:return SimpleNamespace(stdout=' '+self.commit+' third_party/example\n')
            if 'cibuildwheel' in args:(root/'wheelhouse/torch-2.5-cp314-cp314-android_26_arm64_v8a.whl').write_bytes(b'fixture')
            return SimpleNamespace(stdout='')
        with patch.object(s,'host_supported',return_value=True),patch.object(s.shutil,'which',return_value='/usr/bin/git'),patch.object(s.importlib.metadata,'version',return_value='4.3.0'):
            p,r=s.run_build(self.commit,root,runner=runner)
        self.assertTrue(p.is_file());self.assertFalse(r['device_tested']);self.assertIn('https://github.com/pytorch/pytorch.git',calls[1]);self.assertIn('--recursive',calls[5]);self.assertIn('--platform',calls[-1])
    def test_clean_environment(self):
        env=s.build_env({'CIBW_BUILD':'cp314-manylinux_x86_64','CMAKE_TOOLCHAIN_FILE':'bad','CC':'bad','PATH':'ok'})
        self.assertNotIn('CC',env);self.assertNotIn('CMAKE_TOOLCHAIN_FILE',env);self.assertEqual(env['PATH'],'ok');self.assertIn('BUILD_PYTHON=ON',env['CIBW_ENVIRONMENT_ANDROID'])
    def test_unsupported_host(self):
        with patch.object(s,'host_supported',return_value=False),self.assertRaisesRegex(RuntimeError,'Linux'):s.run_build(self.commit,self.fx.root)

if __name__=='__main__':unittest.main(verbosity=2)
