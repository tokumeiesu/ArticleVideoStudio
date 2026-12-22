"""SDK-free candidate packaging and actual voicebank staging tests.
Xcode/Mach-O output is mocked. No managed code or Worldline inference is run.
"""
import importlib.util, io, json, os, pathlib, plistlib, shlex, shutil, subprocess, sys, tempfile, unittest, wave, zipfile
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'Tools'))
import ios_openutau312 as a
import mobile_openutau311 as prior
bank=prior.load('mobile_bank312',ROOT/'Flutter/assets/embedded_python/mobile_teto281.py')
WORLD={'F0','DecodeMgc','DecodeBap','WorldSynthesis','Resample','PhraseSynthNew','PhraseSynthDelete','PhraseSynthAddRequest','PhraseSynthSetCurves','PhraseSynthSynth','AvsMobFreeDouble','AvsMobFreeFloat','AvsMobBapSize'}

def fixture(root,offset=1):
    path=root/'bank.zip';wav=io.BytesIO()
    with wave.open(wav,'wb') as w:w.setparams((1,2,44100,0,'NONE',''));w.writeframes(bytes([offset,1])*300)
    with zipfile.ZipFile(path,'w') as z:
        z.writestr('Teto/character.txt','name=Fixture');z.writestr('Teto/oto.ini','a.wav=あ,0,30,-450,50,10\n'.encode('cp932'));z.writestr('Teto/a.wav',wav.getvalue());z.writestr('Teto/plugin.dll','not data')
    return path,prior.sha(path)

def fake_capture(*args):
    _,cmd,opt,binary=args;name=binary.name;id='@rpath/'+name+'.framework/'+name
    return {('lipo','-archs'):'arm64\n',('vtool','-show-build'):'platform IOS\nminos 16.0\n',('otool','-hv'):'MH_MAGIC_64 ARM64 DYLIB\n',('otool','-D'):str(binary)+':\n'+id+'\n',('otool','-L'):str(binary)+':\n '+id+' (compatibility version 1.0.0, current version 1.0.0)\n /usr/lib/libSystem.B.dylib (compatibility version 1.0.0, current version 1.0.0)\n'+(' @rpath/avs_mobwl.framework/avs_mobwl (compatibility version 1.0.0, current version 1.0.0)\n' if name=='AvsOpenUtau' else ''),('nm','-gU'):'\n'.join('0000000 T _'+x for x in (a.ABI if name=='AvsOpenUtau' else WORLD))}[cmd,opt]

def candidate(root):
    for n in a.NAMES:
        p=root/'Frameworks'/(n+'.framework');p.mkdir(parents=True);(p/n).write_text(n);(p/'Info.plist').write_bytes(plistlib.dumps({'CFBundleExecutable':n,'CFBundleSupportedPlatforms':['iPhoneOS'],'CFBundlePackageType':'FMWK'}))
    p=root/a.RES;p.mkdir();
    for n in ('LICENSE-OPENUTAU.txt','NOTICE-WORLDLINE.txt','publish.log'):(p/n).write_text('fixture')
    (p/'receipt.json').write_text(json.dumps({'status':'NATIVE_AOT_CANDIDATE_NOT_RUNTIME_TESTED','runtimeVerified':False,'coreCommit':prior.CORE,'worldlineCommit':prior.WORLD,'binaries':{n:prior.sha(root/'Frameworks'/(n+'.framework')/n) for n in a.NAMES}}))

class Bank(unittest.TestCase):
    def test_real_stage_and_reuse(self):
        with tempfile.TemporaryDirectory() as td:
            d=pathlib.Path(td);z,h=fixture(d);host=d/'host';host.mkdir()
            self.assertEqual(bank.stage_host_bank(z,h,host),{'sha256':h,'reused':False})
            dest=host/'Singers/official';self.assertTrue((dest/'Teto/a.wav').exists());self.assertFalse((dest/'Teto/plugin.dll').exists())
            self.assertTrue(bank.stage_host_bank(z,h,host)['reused']);self.assertEqual(list((host/'Singers').iterdir()),[dest])
    def test_real_embedded_cpython_stage(self):
        # Actual production bridge code, linked to host CPython. No mobile runtime.
        harness=(ROOT/'Tests/environment280_aivis_hub.py').read_text().split("write_text(r'''",1)[1].split("''')",1)[0]
        with tempfile.TemporaryDirectory() as td:
            t=pathlib.Path(td);(t/'harness.c').write_text(harness);archive,digest=fixture(t)
            flags=shlex.split(subprocess.check_output(['python3-config','--embed','--cflags','--ldflags'],text=True));home=subprocess.check_output(['python3-config','--prefix'],text=True).strip();minor=f'{sys.version_info.major}.{sys.version_info.minor}'
            for i,(bridge,defines) in enumerate([('Core/embedded_python/bridge.c',['-DAVS_PRIVATE_HOME']),('Adapters/iOS/ApplePythonBridge264.c',['-pthread'])]):
                host=t/f'host-{i}';host.mkdir();req=t/f'request-{i}.json';req.write_text(json.dumps({'op':'stage_host_bank','path':str(archive),'sha256':digest,'destination':str(host)}));exe=t/f'bridge-{i}'
                subprocess.run(['cc',*defines,'-DAVS_PY_MINOR="'+minor+'"',str(ROOT/bridge),str(t/'harness.c'),'-o',str(exe),*flags],check=True)
                out=subprocess.check_output([str(exe),home,str(ROOT/'Flutter/assets/embedded_python/mobile_teto281.py'),str(req),str(req)],text=True,timeout=30,env=dict(os.environ,PYTHONPATH='/invalid',PYTHONHOME='/invalid'))
                self.assertEqual([json.loads(x) for x in out.splitlines()],[{'ok':True,'recipe':{'sha256':digest,'reused':False}},{'ok':True,'recipe':{'sha256':digest,'reused':True}}]);self.assertTrue((host/'Singers/official/Teto/a.wav').is_file())
    def test_repair_and_old_bank_outside_scan_root(self):
        with tempfile.TemporaryDirectory() as td:
            d=pathlib.Path(td);z,h=fixture(d);host=d/'host';host.mkdir();bank.stage_host_bank(z,h,host)
            dest=host/'Singers/official/Teto/a.wav';dest.write_text('corrupt')
            self.assertFalse(bank.stage_host_bank(z,h,host)['reused']);self.assertEqual(dest.read_bytes()[:4],b'RIFF');self.assertEqual(len(list(host.glob('avs-bank-recovery-*'))),1);self.assertEqual(len(list((host/'Singers').iterdir())),1)
            z,h2=fixture(d,2);self.assertNotEqual(h,h2);self.assertFalse(bank.stage_host_bank(z,h2,host)['reused'])
    def test_wrong_hash_or_unknown_singer_fail_closed(self):
        with tempfile.TemporaryDirectory() as td:
            d=pathlib.Path(td);z,h=fixture(d);host=d/'host';host.mkdir()
            with self.assertRaises(ValueError):bank.stage_host_bank(z,'0'*64,host)
            (host/'Singers/other').mkdir(parents=True)
            with self.assertRaises(ValueError):bank.stage_host_bank(z,h,host)
            self.assertFalse((host/'Singers/official').exists())
    def test_failed_exchange_restores_previous(self):
        with tempfile.TemporaryDirectory() as td:
            d=pathlib.Path(td);z,h=fixture(d);host=d/'host';host.mkdir();bank.stage_host_bank(z,h,host);file=host/'Singers/official/Teto/a.wav';old=file.read_bytes();z,h=fixture(d,2)
            real=pathlib.Path.rename
            def fail(self,dest):
                if self.name=='bank' and pathlib.Path(dest).name=='official':raise OSError('mock exchange error')
                return real(self,dest)
            with patch.object(pathlib.Path,'rename',fail),self.assertRaises(OSError):bank.stage_host_bank(z,h,host)
            self.assertEqual(file.read_bytes(),old)
    def test_dispatch_and_link_rejection(self):
        with tempfile.TemporaryDirectory() as td:
            d=pathlib.Path(td);z,h=fixture(d);host=d/'host';host.mkdir();(host/'Singers').mkdir();(host/'Singers/official').symlink_to(d,target_is_directory=True)
            reply=json.loads(bank.dispatch(json.dumps({'op':'stage_host_bank','path':str(z),'sha256':h,'destination':str(host)})));self.assertFalse(reply['ok']);self.assertTrue((host/'Singers/official').is_symlink())
class Packaging(unittest.TestCase):
    def test_project_real_refs_and_rooting(self):
        import xml.etree.ElementTree as ET
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td);native=p/'avs_mobwl.framework/avs_mobwl';root=ET.fromstring(a.project(p,native));self.assertEqual(root.findtext('PropertyGroup/TargetFramework'),'net10.0');self.assertEqual(root.findtext('PropertyGroup/NativeLib'),'Shared');self.assertEqual(len(root.findall('ItemGroup/ProjectReference')),2);self.assertFalse(root.findall('ItemGroup/Reference'));self.assertEqual({r.attrib['Include'] for r in root.findall('ItemGroup/TrimmerRootAssembly')},{'OpenUtau.Core','OpenUtau.Plugin.Builtin','YamlDotNet','Newtonsoft.Json'});self.assertEqual(root.find('ItemGroup/NativeLibrary').get('Include'),str(native))
    def test_candidate_receipt_and_tamper(self):
        with tempfile.TemporaryDirectory() as td:
            d=pathlib.Path(td);candidate(d);self.assertFalse(a.verify(d,capture_fn=fake_capture)['runtimeVerified']);(d/'Frameworks/AvsOpenUtau.framework/AvsOpenUtau').write_text('changed')
            with self.assertRaisesRegex(ValueError,'hash mismatch'):a.verify(d,capture_fn=fake_capture)
    def test_reject_simulator_wrong_abi_dependency(self):
        with tempfile.TemporaryDirectory() as td:
            d=pathlib.Path(td);candidate(d)
            for override in ({'vtool':'platform IOSSIMULATOR\nminos 16.0\n'},{'nm':'000 T _other'},{'otool -L':'file:\n @rpath/unknown.dylib (compatibility version 1.0.0, current version 1.0.0)'}):
                def cap(*args):return override.get(' '.join(args[1:3]),override.get(args[1],fake_capture(*args)))
                with self.assertRaises(ValueError):a.verify(d,capture_fn=cap)
    def test_attach_and_rollback(self):
        with tempfile.TemporaryDirectory() as td:
            d=pathlib.Path(td);stage=d/'stage';stage.mkdir();candidate(stage);bundle=d/'bundle';bundle.mkdir();(bundle/'Frameworks').mkdir()
            original=a.verify
            with patch.object(a,'verify',side_effect=lambda p:original(p,capture_fn=fake_capture)):
                a.attach(stage,bundle);self.assertTrue((bundle/'Frameworks/AvsOpenUtau.framework/AvsOpenUtau').exists());self.assertFalse(original(bundle,capture_fn=fake_capture)['runtimeVerified'])
                with self.assertRaises(ValueError):a.attach(stage,bundle)
            bad=d/'bad';bad.mkdir();(bad/'Frameworks').mkdir()
            def fail(p):
                if p==bad:raise ValueError('fixture verification failed')
                return original(p,capture_fn=fake_capture)
            with patch.object(a,'verify',side_effect=fail),self.assertRaises(ValueError):a.attach(stage,bad)
            self.assertEqual(list((bad/'Frameworks').iterdir()),[]);self.assertFalse((bad/a.RES).exists())
    def test_non_mac_guard(self):
        with tempfile.TemporaryDirectory() as td:
            dest=pathlib.Path(td)/'candidate'
            with patch.object(a.sys,'platform','linux'),self.assertRaises(RuntimeError):a.prepare(dest)
            self.assertFalse(dest.exists())
class Wiring(unittest.TestCase):
    def test_no_gui_platform_branch_and_real_publish(self):
        lib=ROOT/'Flutter/lib';client=(lib/'mobile_openutau312.dart').read_text();daw=(lib/'daw_runtime.dart').read_text();gui=(lib/'midi_docks.dart').read_text();setup=(lib/'environment_setup.dart').read_text()
        self.assertIn('platform.openBundledOpenUtau()',client);self.assertNotIn('DynamicLibrary.open(',client);self.assertIn('Isolate.run',client);self.assertIn('verifyMobileOpenUtauWave(bytes)',client);self.assertIn('stageMobileTetoForHost(root,_cancel)',client);self.assertIn("'op':'probe'",client);self.assertIn("'op':'render'",client);self.assertIn('session.render(root,plan',daw);self.assertIn("'OpenUtau WORLDLINE 歌唱',check:session.check",daw);self.assertIn('mobileOpenUtauAvailable)TextButton',gui);self.assertIn('setupMobileOpenUtau(context)',setup)
        for name in ('Android','iOS','Windows','Linux','macOS'):self.assertIn('openBundledOpenUtau()', (ROOT/'Adapters'/name/'native_library.dart').read_text())
    def test_native_export_root_and_opt_in(self):
        cs=(ROOT/'Adapters/iOS/BuildSupport/AvsOpenUtau312Exports.cs').read_text();adapter=(ROOT/'Adapters/iOS/build_adapter.py').read_text()
        for name in a.ABI:self.assertIn('EntryPoint="'+name+'"',cs)
        self.assertIn('RegisterBuiltin(typeof(',cs);self.assertIn('CallManaged',cs);self.assertIn('AVS_NEXT_OPENUTAU_IOS',adapter);self.assertIn('ios_openutau312.attach',adapter)
if __name__=='__main__':unittest.main(verbosity=2)
