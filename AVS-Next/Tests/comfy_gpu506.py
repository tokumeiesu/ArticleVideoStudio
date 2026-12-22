"""Host fixtures only for iOS loader/Android GPU build orchestration.
No mobile GPU or signing claims; real CPU tensor checks remain in comfy_tensor497.
"""
import json,os,sys,tempfile,unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/embedded_python'
sys.path[:0]=[str(ASSETS),str(ASSETS/'Packaging-E11c-25.0.zip'),str(ROOT/'Adapters/Android')]
import comfy_ios_probe506 as p
import comfy_probe496 as probe
import torch_toolchain501 as tools
import torch_source500 as source

class IOSProbeTests(unittest.TestCase):
    def setUp(self):
        t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup);self.app=Path(t.name)/'Runner.app';self.home=self.app/'python';self.std=self.home/'lib'/('python'+'.'.join(map(str,sys.version_info[:2])));(self.std/'torch').mkdir(parents=True)
        self.package=self.std/'torch/__init__.py';self.package.write_text('pass')
        self.marker=self.std/'torch/_C.cpython-315-ios.fwork';self.marker.write_text('Frameworks/torch._C.framework/torch._C')
        self.binary=self.app/self.marker.read_text();self.binary.parent.mkdir(parents=True);self.binary.write_bytes(b'fixture, not Mach-O')
        self.origin=self.binary.with_name('torch._C.origin');self.origin.write_text(self.marker.relative_to(self.app).as_posix())
        self.receipt=self.std/'_avs_ios_torch_probe506.json';self.receipt.write_text(json.dumps(dict(schema=1,closure_id='a'*64,version='2.5')))
    def test_identity(self):
        r,pkg,marker,binary=p.ios_identity506(self.home);self.assertEqual((pkg,marker,binary),(self.package,self.marker,self.binary));self.assertEqual(r['closure_id'],'a'*64)
    def test_wrong_origin(self):
        self.origin.write_text('python/other');
        with self.assertRaisesRegex(ValueError,'origin mismatch'):p.ios_identity506(self.home)
    def test_wrong_marker(self):
        self.marker.write_text('../outside');
        with self.assertRaisesRegex(ValueError,'marker mismatch'):p.ios_identity506(self.home)
    def test_missing_receipt(self):
        self.receipt.unlink()
        with self.assertRaisesRegex(ValueError,'missing'):p.ios_identity506(self.home)
    def test_linked_binary(self):
        dest=self.binary.with_name('other');self.binary.rename(dest);self.binary.symlink_to(dest)
        with self.assertRaisesRegex(ValueError,'linked'):p.ios_identity506(self.home)
    def test_framework_loader_identity(self):
        class Loader:pass
        core=SimpleNamespace(__name__='torch._C',__file__=str(self.marker),__spec__=SimpleNamespace(loader=Loader(),origin=str(self.binary)))
        with patch.object(p.importlib.machinery,'AppleFrameworkLoader',Loader,create=True):
            self.assertTrue(p.ios_core506(core,self.marker,self.binary));core.__spec__.origin=str(self.marker);self.assertFalse(p.ios_core506(core,self.marker,self.binary));core.__spec__.origin=str(self.binary);core.__spec__.loader=object();self.assertFalse(p.ios_core506(core,self.marker,self.binary))
    def test_approval_and_platform_gate(self):
        with self.assertRaisesRegex(ValueError,'iOS'):p.ios_torch506({'approved':True})
        with patch.object(sys,'platform','ios'),self.assertRaisesRegex(ValueError,'approval'):p.ios_torch506({})
    def test_wrong_spec_rejected_before_import(self):
        with patch.object(sys,'platform','ios'),patch.object(sys,'prefix',str(self.home)),patch.object(p.importlib.util,'find_spec',return_value=SimpleNamespace(origin='/outside')),patch.object(p.importlib,'import_module') as imp:
            with self.assertRaisesRegex(ValueError,'origin mismatch'):p.ios_torch506({'approved':True})
            imp.assert_not_called()
    def test_persistent_dispatch(self):
        fake=SimpleNamespace(__file__=str(self.package),__version__='2.5')
        with patch.object(sys,'platform','ios'),patch.object(sys,'prefix',str(self.home)),patch.object(p.importlib.util,'find_spec',return_value=SimpleNamespace(origin=str(self.package))),patch.object(p.importlib,'import_module',return_value=fake),patch.dict(sys.modules,{'torch':fake}),patch.object(p,'tensor497',return_value={'native_core':True,'cpu_ok':True,'devices':[]}):
            r=json.loads(p.dispatch('{"op":"mobile_ios_torch506","approved":true}'))['recipe'];self.assertTrue(r['already_loaded']);self.assertFalse(r['mps_fallback_requested_off']);self.assertFalse(r['runtime_ready']);self.assertFalse(r['official_backend'])
    def test_concat(self):
        names=('comfy_source480','comfy_frontend481','comfy_mobile492','comfy_mobile493','comfy_native494','comfy_native495','comfy_probe496','comfy_ios_identity521','comfy_ios_probe506');code='\n'.join((ASSETS/(n+'.py')).read_text() for n in names);self.assertLess(len(code.encode()),100000);ns={};exec(code,ns);r=json.loads(ns['dispatch']('{"op":"mobile_ios_torch506"}'));self.assertFalse(r['ok']);self.assertIn('iOS',r['error'])
    def test_ui_and_build_wiring(self):
        dart=(ROOT/'Adapters/iOS/native_library.dart').read_text();self.assertIn('match.group(1)!=match.group(2)',dart);self.assertIn("!='python/$name'",dart)
        self.assertIn('_avs_ios_torch_probe506.json',(ROOT/'Adapters/iOS/torch_acquire503.py').read_text());self.assertIn('probeIosTorch506Session',(ROOT/'Flutter/lib/comfy_upstream_service479.dart').read_text())

class StageReceiptTests(unittest.TestCase):
    def test_real_stage_receipt(self):
        import comfy_torch_ios503 as fixture
        f=fixture.IOS503();f.setUp();self.addCleanup(f.doCleanups);f.wheel()
        r=f.stage_plan();receipt=json.loads((f.std/'_avs_ios_torch_probe506.json').read_text());self.assertEqual(receipt,dict(schema=1,closure_id=r['closure_id'],version='2.5'))
        # This is an unsigned structural fixture, not an actual Apple import.
        self.assertFalse(r['signed']);self.assertFalse(r['runtime_ready'])

class AndroidProfileTests(unittest.TestCase):
    def test_profile_flags(self):
        self.assertIn('USE_VULKAN=OFF',source.build_env({})['CIBW_ENVIRONMENT_ANDROID']);self.assertIn('USE_VULKAN=ON',source.build_env({tools.PROFILE_ENV:'vulkan'})['CIBW_ENVIRONMENT_ANDROID'])
        with self.assertRaises(ValueError):source.build_env({tools.PROFILE_ENV:'anything'})
    def test_wsl_profile_forwarding(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);calls=[]
            def run(args,**kw):
                calls.append(args)
                if 'wslpath' in args:return SimpleNamespace(stdout='/mnt/c/fixture\n')
                dest=root/'result';(dest/'fixture.whl').write_bytes(b'fixture');(dest/'builder.json').write_text(json.dumps(dict(commit='a'*40,cibuildwheel=tools.CIBW_VERSION,device_tested=False,toolchain_policy=501,profile='vulkan')));return SimpleNamespace(stdout='')
            with patch.object(sys,'platform','win32'),patch.dict(os.environ,{tools.PROFILE_ENV:'vulkan'}),patch.object(tools.sdk502,'approved',return_value=False):
                _,r=tools.build('a'*40,root,runner=run)
            self.assertEqual(calls[-1][-2:],['--profile','vulkan']);self.assertEqual(r['profile'],'vulkan')
    def test_cpu_cache_not_reused_for_vulkan(self):
        from comfy_torch_toolchain501 import ToolTests
        ToolTests.setUpClass();self.addCleanup(ToolTests.doClassCleanups)
        f=ToolTests();f.setUp();self.addCleanup(f.doCleanups);f.fx.wheel()
        with patch.dict(os.environ,{tools.PROFILE_ENV:'cpu'}):f.prepare(builder=f.builder)
        calls=[]
        def build(c,w):
            calls.append(c);wheel,r=f.builder(c,w);return wheel,{**r,'profile':'vulkan'}
        with patch.dict(os.environ,{tools.PROFILE_ENV:'vulkan'}):
            r=f.prepare(f.fresh(),builder=build);self.assertFalse(r['source_build']['cache_reused']);self.assertEqual(calls,[f.commit]);self.assertEqual(len(list((f.fx.cache/'source501').glob('*.json'))),2)
            r=f.prepare(f.fresh(),builder=lambda *_:self.fail('Vulkan profile recompiled'));self.assertTrue(r['source_build']['cache_reused'])
    def test_vulkan_available_but_no_gpu_execution(self):
        import torch
        # A CPU tensor masquerading as a Vulkan transfer must not pass.
        with patch.object(torch,'is_vulkan_available',return_value=True,create=True),patch.object(torch.Tensor,'vulkan',lambda x:x,create=True):
            r=probe.tensor497(torch,lambda _:True)
        row=next(x for x in r['devices'] if x['device']=='vulkan');self.assertEqual(row['state'],'failed');self.assertIn('unexpected tensor device',row['error']);self.assertTrue(r['cpu_ok'])
if __name__=='__main__':unittest.main(verbosity=2)
