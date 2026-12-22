"""Host toolchain orchestration with mocked SDK/WSL, actual fixture wheel assembly."""
import json, os, subprocess, sys, unittest, zipfile
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
import comfy_torch_acquire499 as f
import torch_source500 as s
import torch_toolchain501 as t
import torch_acquire499 as a

class ToolTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        f.AcquireTests.setUpClass();cls.addClassCleanup(f.AcquireTests.doClassCleanups)
    def setUp(self):
        self.fx=f.AcquireTests();self.fx.setUp();self.addCleanup(self.fx.doCleanups);self.commit='a'*40
    def acquirer(self,cache,assets,**kw):return a.acquire(cache,assets,fetch=self.fx.fetch,transfer=self.fx.transfer,**kw)
    def builder(self,commit,work):
        return next(self.fx.root.glob('torch-*.whl')),dict(commit=commit,device_tested=False,cibuildwheel=t.CIBW_VERSION)
    def prepare(self,archive=None,**kw):return s.prepare(SimpleNamespace(source=f.fixture.ROOT),archive or self.fx.archive,self.commit,cache=self.fx.cache,acquirer=self.acquirer,**kw)
    def fresh(self):
        p=self.fx.root/'second.zip'
        with zipfile.ZipFile(p,'w') as z:z.writestr('lib/python3.14/encodings/__init__.py','pass')
        return p
    def test_cache_skips_build_and_dependency_network(self):
        self.fx.wheel(deps=['helper']);self.fx.wheel('helper','1.0','py3-none-any')
        r=self.prepare(builder=self.builder);self.assertFalse(r['source_build']['cache_reused']);self.fx.calls.clear()
        def never(*args):self.fail('recompiled cached wheel')
        r=self.prepare(self.fresh(),builder=never);self.assertTrue(r['source_build']['cache_reused']);self.assertEqual(self.fx.calls,[])
    def test_tampered_wheel_rejected(self):
        self.fx.wheel();self.prepare(builder=self.builder)
        wheel=next(self.fx.cache.glob('*/*.whl'));wheel.write_bytes(b'bad');p=self.fresh();before=p.read_bytes()
        with self.assertRaisesRegex(ValueError,'hash/identity'):self.prepare(p,builder=self.builder)
        self.assertEqual(p.read_bytes(),before)
    def test_tampered_lock_rejected(self):
        self.fx.wheel();self.prepare(builder=self.builder);next(self.fx.cache.glob('*/lock498.json')).write_text('{}')
        with self.assertRaisesRegex(ValueError,'lock mismatch'):self.prepare(self.fresh(),builder=self.builder)
    def test_bad_provenance_rejected(self):
        self.fx.wheel()
        with self.assertRaisesRegex(ValueError,'provenance'):self.prepare(builder=lambda c,w:(next(self.fx.root.glob('*.whl')),{'commit':'b'*40,'device_tested':False}))
    def test_failed_bundle_not_cached(self):
        self.fx.wheel();before=self.fx.archive.read_bytes()
        with patch.object(f.B,'stage',side_effect=ValueError('invalid ELF')),self.assertRaisesRegex(ValueError,'invalid ELF'):self.prepare(builder=self.builder)
        self.assertEqual(self.fx.archive.read_bytes(),before);self.assertEqual(list((self.fx.cache/'source501').glob('*.json')),[])
    def test_provision_private_venv(self):
        calls=[]
        def run(args,**kw):calls.append(args);self.assertTrue(kw['check'])
        p=t.provision(self.fx.root,{},runner=run)
        self.assertEqual(p,self.fx.root/'builder-venv/bin/python');self.assertIn('cibuildwheel=='+t.CIBW_VERSION,calls[1]);self.assertIn('--isolated',calls[1]);self.assertEqual(calls[2][-1],'check')
    def test_sdk_missing(self):
        with patch.object(t.Path,'home',return_value=self.fx.root),self.assertRaisesRegex(RuntimeError,'sdkmanager'):t.sdk_env({})
    def test_sdk_selects_native_path(self):
        sdk=self.fx.root/'Android/Sdk';p=sdk/'cmdline-tools/latest/bin/sdkmanager';p.parent.mkdir(parents=True);p.touch()
        with patch.object(t.Path,'home',return_value=self.fx.root),patch.object(t.shutil,'which',return_value='/usr/bin/java'):
            env=t.sdk_env({'ANDROID_HOME':'C:\\SDK','ANDROID_NDK_HOME':'C:\\NDK'})
        self.assertEqual(env['ANDROID_HOME'],str(sdk));self.assertNotIn('ANDROID_NDK_HOME',env);self.assertEqual(env['ANDROID_API_LEVEL'],'26')
    def test_wsl_prefix(self):
        self.assertEqual(t.wsl_prefix({}),['wsl.exe','--exec']);self.assertEqual(t.wsl_prefix({t.DISTRO_ENV:'Ubuntu-24.04'}),['wsl.exe','-d','Ubuntu-24.04','--exec'])
        with self.assertRaises(ValueError):t.wsl_prefix({t.DISTRO_ENV:'--root'})
    def test_wsl_dispatch_and_receipt(self):
        root=self.fx.root/'work';root.mkdir();calls=[]
        def run(args,**kw):
            calls.append(args);self.assertTrue(kw['check'])
            if 'wslpath' in args:return SimpleNamespace(stdout='/mnt/c/path with space\n')
            dest=root/'result';(dest/'torch-fixture.whl').write_bytes(b'fixture');(dest/'builder.json').write_text(json.dumps(dict(commit=self.commit,cibuildwheel=t.CIBW_VERSION,device_tested=False,toolchain_policy=501)))
            return SimpleNamespace(stdout='')
        with patch.object(t.sys,'platform','win32'),patch.dict(os.environ,{t.DISTRO_ENV:'Ubuntu-24.04'}):p,r=t.build(self.commit,root,runner=run)
        self.assertEqual(len(calls),3);self.assertEqual(calls[-1][:4],['wsl.exe','-d','Ubuntu-24.04','--exec']);self.assertIn('/mnt/c/path with space',calls[-1]);self.assertTrue(p.is_file())
    def test_wsl_failure_propagates(self):
        root=self.fx.root/'work';root.mkdir()
        with patch.object(t.sys,'platform','win32'),self.assertRaises(subprocess.CalledProcessError):t.build(self.commit,root,runner=lambda *a,**k:(_ for _ in ()).throw(subprocess.CalledProcessError(1,a)))

if __name__=='__main__':unittest.main(verbosity=2)
