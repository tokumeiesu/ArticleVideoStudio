"""Host-only route/transfer tests: no real .NET, WSL or device compilation."""
import json,os,pathlib,shutil,sys,tempfile,unittest
from types import SimpleNamespace
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'Tools'))
import mobile_openutau315 as m
import android_openutau313 as a
import ios_openutau312 as i
HOST_PATH=os.environ.get('PATH','')
class Routes(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=pathlib.Path(self.tmp.name);self.ctx=SimpleNamespace(work=self.root,run=lambda *args:None)
        env=patch.dict(os.environ,{'PATH':HOST_PATH},clear=True);env.start();self.addCleanup(env.stop)
    def report(self):return json.loads((self.root/'openutau315-build.json').read_text())
    def test_default_missing_and_required(self):
        with patch.object(m,'probe',return_value=['.NET 10 SDK']):
            self.assertIsNone(m.prepare('android',self.ctx));self.assertEqual(self.report()['status'],'not-bundled');self.assertFalse(self.report()['runtimeVerified'])
            os.environ['AVS_NEXT_OPENUTAU_ANDROID']='1'
            with self.assertRaisesRegex(RuntimeError,'Required OpenUtau'):m.prepare('android',self.ctx)
    def test_disabled_and_bad_policy(self):
        os.environ['AVS_NEXT_OPENUTAU_ANDROID']='0'
        with patch.object(m,'probe',side_effect=AssertionError('probe called')):self.assertIsNone(m.prepare('android',self.ctx))
        os.environ['AVS_NEXT_OPENUTAU_ANDROID']='yes';self.assertRaises(ValueError,m.prepare,'android',self.ctx)
    def test_android_available_build_and_verify(self):
        with patch.object(m,'probe',return_value=[]),patch.object(m.prior,'android_tools',return_value=(None,None,None,'readelf')),patch.object(a,'prepare') as prep,patch.object(a,'verify') as verify:
            p=m.prepare('android',self.ctx);prep.assert_called_once_with(p);verify.assert_called_once_with(p,'readelf');self.assertEqual(p.name,'OpenUtau313');self.assertEqual(self.report()['status'],'candidate-verified-not-runtime-tested')
    def test_ios_available_and_failure_no_fallback(self):
        with patch.object(m,'probe',return_value=[]),patch.object(i,'prepare') as prep,patch.object(i,'verify') as verify:
            p=m.prepare('ios',self.ctx);prep.assert_called_once_with(p);verify.assert_called_once_with(p)
            verify.side_effect=ValueError('bad framework')
            with self.assertRaisesRegex(ValueError,'bad framework'):m.prepare('ios',self.ctx)
            self.assertEqual(self.report()['status'],'failed')
    def test_android_build_failure_no_fallback(self):
        with patch.object(m,'probe',return_value=[]),patch.object(m.prior,'android_tools',return_value=(None,None,None,'readelf')),patch.object(a,'prepare',side_effect=RuntimeError('compiler failed')):
            with self.assertRaisesRegex(RuntimeError,'compiler failed'):m.prepare('android',self.ctx)
            self.assertEqual(self.report()['status'],'failed')
    def test_wsl_argument_boundaries_and_host_reverify(self):
        calls=[];self.ctx.run=lambda *args:calls.append(args)
        with patch.object(m.sys,'platform','win32'),patch.object(m,'wsl_prefix',return_value=['wsl.exe','--exec']),patch.object(m,'wpath',side_effect=['/mnt/c/AVS Space/Tools/mobile_openutau315.py','/mnt/c/build space']),patch.object(m,'wsl_probe',return_value=[]),patch.object(m.prior,'android_tools',return_value=(None,None,None,'windows-readelf.exe')),patch.object(a,'verify') as verify,patch.object(a,'prepare',side_effect=AssertionError('Windows compile')):
            p=m.prepare('android',self.ctx);verify.assert_called_once_with(p,'windows-readelf.exe')
        self.assertEqual(calls[0][-3:],('/mnt/c/AVS Space/Tools/mobile_openutau315.py','--transfer','/mnt/c/build space/OpenUtau313'));self.assertEqual(self.report()['route'],'WSL Linux x64')
    def test_wsl_no_sdk_and_missing_wsl(self):
        with patch.object(m.sys,'platform','win32'),patch.object(m,'wsl_prefix',side_effect=RuntimeError('no WSL')):
            self.assertIsNone(m.prepare('android',self.ctx));self.assertIn('no WSL',self.report()['reason'])
        with patch.object(m.sys,'platform','win32'),patch.object(m,'wsl_prefix',return_value=['wsl.exe','--exec']),patch.object(m,'wpath',return_value='/tmp/script'),patch.object(m,'wsl_probe',return_value=['Linux NDK missing']):
            self.assertIsNone(m.prepare('android',self.ctx));self.assertIn('Linux NDK',self.report()['reason'])
    def test_wsl_probe_protocol(self):
        for out in ('',m.MARK+'{}',m.MARK+'[1]',m.MARK+'[]\n'+m.MARK+'[]'):
            with patch.object(m,'capture',return_value=out):self.assertRaises(ValueError,m.wsl_probe,['wsl'],'/script')
        with patch.object(m,'capture',return_value='other\n'+m.MARK+'["SDK missing"]'):self.assertEqual(m.wsl_probe(['wsl'],'/script'),['SDK missing'])
    def test_wsl_prefix_validation(self):
        with patch.object(m.shutil,'which',return_value='wsl.exe'):
            self.assertEqual(m.wsl_prefix(),['wsl.exe','--exec']);os.environ['AVS_NEXT_OPENUTAU_WSL_DISTRO']='Ubuntu 24.04';self.assertEqual(m.wsl_prefix(),['wsl.exe','-d','Ubuntu 24.04','--exec'])
            os.environ['AVS_NEXT_OPENUTAU_WSL_DISTRO']='--exec';self.assertRaises(ValueError,m.wsl_prefix)
    def test_transfer_only_verified_artifacts_and_rollback(self):
        dest=self.root/'OpenUtau313';expected=(*a.LIBS,*a.NOTICES,a.RECEIPT)
        def build(p):
            p.mkdir();[(p/n).write_text(n) for n in expected];(p/'extra').write_text('not copied')
        def verify(p,tool):
            self.assertTrue(all((p/n).read_text()==n for n in expected));return {'runtimeVerified':False}
        with patch.object(m,'discover_linux_sdk'),patch.object(m,'probe',return_value=[]),patch.object(m.prior,'android_tools',return_value=(None,None,None,'readelf')),patch.object(a,'prepare',side_effect=build),patch.object(a,'verify',side_effect=verify):
            original=m.shutil.copy2
            def fail(src,dst):
                if src.name==a.WORLD:raise OSError('copy failed')
                return original(src,dst)
            with patch.object(m.shutil,'copy2',side_effect=fail):self.assertRaises(OSError,m.transfer_linux_candidate,dest)
            self.assertFalse(dest.exists());self.assertEqual(list(self.root.iterdir()),[])
            self.assertFalse(m.transfer_linux_candidate(dest)['runtimeVerified']);self.assertEqual({p.name for p in dest.iterdir()},set(expected));self.assertRaises(ValueError,m.transfer_linux_candidate,dest)
    def test_wsl_failed_publish_log_survives(self):
        dest=self.root/'OpenUtau313'
        def fail(candidate):
            (candidate.parent/'openutau313-publish.log').write_text('AOT failure detail');raise RuntimeError('compiler failed')
        with patch.object(m,'discover_linux_sdk'),patch.object(m,'probe',return_value=[]),patch.object(m.prior,'android_tools',return_value=(None,None,None,'readelf')),patch.object(a,'prepare',side_effect=fail):
            with self.assertRaisesRegex(RuntimeError,'compiler failed'):m.transfer_linux_candidate(dest)
        self.assertFalse(dest.exists());self.assertEqual((self.root/'openutau315-wsl-publish.log').read_text(),'AOT failure detail')
    def test_ios_attached_metadata_and_notice_drift(self):
        import runpy,shutil
        fixtures=runpy.run_path(str(ROOT/'Tests/environment312_openutau_host.py'))
        stage=self.root/'stage';stage.mkdir();fixtures['candidate'](stage);bundle=self.root/'bundle';shutil.copytree(stage,bundle)
        cap=fixtures['fake_capture'];self.assertFalse(i.verify_attached(stage,bundle,capture_fn=cap)['runtimeVerified'])
        for rel in (i.RES+'/NOTICE-WORLDLINE.txt',i.RES+'/receipt.json','Frameworks/AvsOpenUtau.framework/Info.plist'):
            p=bundle/rel;old=p.read_bytes()
            if rel.endswith('Info.plist'):
                import plistlib
                v=plistlib.loads(old);v['CFBundleName']='changed';p.write_bytes(plistlib.dumps(v))
            else:p.write_bytes(old+b' ')
            with self.assertRaisesRegex(ValueError,'drift'):i.verify_attached(stage,bundle,capture_fn=cap)
            p.write_bytes(old)
    @unittest.skipUnless(all(shutil.which(n) for n in ('clang','ld.lld','readelf')),'ARM64 cross linker unavailable')
    def test_actual_arm64_elf_transfer_reverification(self):
        import runpy
        fixture=runpy.run_path(str(ROOT/'Tests/environment313_android_openutau.py'))['ActualELF']('test_actual_arm64_elf_and_receipt')
        self.addCleanup(fixture.doCleanups);fixture.setUp()
        dest=self.root/'OpenUtau313';tool=fixture.tool
        with patch.object(m,'discover_linux_sdk'),patch.object(m,'probe',return_value=[]),patch.object(m.prior,'android_tools',return_value=(None,None,None,tool)),patch.object(a,'prepare',side_effect=lambda p:shutil.copytree(fixture.stage,p)):
            r=m.transfer_linux_candidate(dest)
        self.assertEqual(r,a.verify(fixture.stage,tool));self.assertFalse(r['runtimeVerified'])
        (dest/a.HOST).write_bytes(b'bad')
        with self.assertRaises((ValueError,RuntimeError)):a.verify(dest,tool)
    def test_malformed_wsl_response_fails_closed(self):
        with patch.object(m.sys,'platform','win32'),patch.object(m,'wsl_prefix',return_value=['wsl.exe','--exec']),patch.object(m,'wpath',return_value='/tmp/script'),patch.object(m,'wsl_probe',side_effect=ValueError('malformed reply')):
            self.assertRaises(ValueError,m.prepare,'android',self.ctx);self.assertEqual(self.report()['status'],'failed')
    def test_ordinary_adapter_dispatch(self):
        for target in ('Android','iOS'):
            s=(ROOT/'Adapters'/target/'build_adapter.py').read_text();self.assertIn('mobile_openutau315.prepare(',s)
        self.assertIn("'mobile_openutau315'",(ROOT/'Tools/build.py').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
