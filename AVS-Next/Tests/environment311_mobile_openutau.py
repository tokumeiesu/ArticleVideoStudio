"""Host tests for preparation/receipt and bank admission, not real OpenUtau inference."""
import hashlib, io, json, os, pathlib, runpy, shutil, subprocess, sys, tempfile, unittest, wave, zipfile
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'Tools'))
import mobile_openutau311 as m

def fixture_preparation(target,out):
    # Synthetic artifacts test transactional preparation; not native binaries.
    for name in ['managed/OpenUtau.Core.dll','managed/OpenUtau.Plugin.Builtin.dll','NOTICE-WORLDLINE.txt','LICENSE-OPENUTAU.txt']+(['native/libavs_mobwl.so'] if target=='android' else ['native/avs_mobwl.framework/avs_mobwl','native/avs_mobwl.framework/Info.plist']):
        p=out/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(name.encode())

def bank_fixture(root):
    wav=io.BytesIO()
    with wave.open(wav,'wb') as w:w.setparams((1,2,44100,0,'NONE',''));w.writeframes(b'\x10\x01'*200)
    archive=root/'bank.zip';receipt=root/'data.json'
    with zipfile.ZipFile(archive,'w') as z:
        z.writestr('bank/character.txt','name=Teto fixture');z.writestr('bank/oto.ini','a.wav=あ,0,30,-450,50,10\n'.encode('cp932'));z.writestr('bank/a.wav',wav.getvalue());z.writestr('bank/untrusted.dll',b'ignored');z.writestr('bank/extra.exe',b'ignored')
    receipt.write_text(json.dumps({'source':m.BANK_URL,'sha256':m.sha(archive)}));return archive,receipt

class Prepare(unittest.TestCase):
    def test_android_and_ios_transaction_and_reuse(self):
        with tempfile.TemporaryDirectory() as td:
            for t in ('android','ios'):
                dest=pathlib.Path(td)/t
                with patch.object(m,t+'_prepare',side_effect=lambda scratch,out:fixture_preparation(t,out)) as mock:
                    result=m.prepare(t,dest);self.assertEqual(result['status'],'PREPARED_NOT_FLUTTER_HOSTED');self.assertFalse(result['runtimeVerified']);self.assertEqual(m.prepare(t,dest),result);self.assertEqual(mock.call_count,1)
    def test_failed_preparation_does_not_publish(self):
        with tempfile.TemporaryDirectory() as td:
            dest=pathlib.Path(td)/'out'
            def fail(scratch,out):fixture_preparation('android',out);raise RuntimeError('mock build failed')
            with patch.object(m,'android_prepare',side_effect=fail),self.assertRaises(RuntimeError):m.prepare('android',dest)
            self.assertFalse(dest.exists());self.assertEqual(list(pathlib.Path(td).iterdir()),[])
    def test_missing_artifact_rejected(self):
        with tempfile.TemporaryDirectory() as td:
            dest=pathlib.Path(td)/'out'
            def partial(scratch,out):fixture_preparation('ios',out);(out/'managed/OpenUtau.Core.dll').unlink()
            with patch.object(m,'ios_prepare',side_effect=partial),self.assertRaises(ValueError):m.prepare('ios',dest)
            self.assertFalse(dest.exists())
    def test_changed_artifact_rejected_without_replacing(self):
        with tempfile.TemporaryDirectory() as td:
            dest=pathlib.Path(td)/'out'
            with patch.object(m,'android_prepare',side_effect=lambda s,o:fixture_preparation('android',o)):m.prepare('android',dest)
            file=dest/'managed/OpenUtau.Core.dll';file.write_bytes(b'changed')
            with patch.object(m,'android_prepare') as build,self.assertRaises(ValueError):m.prepare('android',dest)
            build.assert_not_called();self.assertEqual(file.read_bytes(),b'changed')
    def test_linked_artifact_rejected(self):
        with tempfile.TemporaryDirectory() as td:
            dest=pathlib.Path(td)/'out';outside=pathlib.Path(td)/'external';outside.write_bytes(b'outside')
            with patch.object(m,'android_prepare',side_effect=lambda s,o:fixture_preparation('android',o)):m.prepare('android',dest)
            (dest/'managed/link.dll').symlink_to(outside)
            with self.assertRaises(ValueError):m.verify(dest,'android')
    def test_wrong_target_rejected(self):
        with tempfile.TemporaryDirectory() as td:
            dest=pathlib.Path(td)/'out'
            with self.assertRaises(ValueError):m.prepare('windows',dest)
            with patch.object(m,'android_prepare',side_effect=lambda s,o:fixture_preparation('android',o)):m.prepare('android',dest)
            with self.assertRaises(ValueError):m.verify(dest,'ios')
    def test_android_sdk_discovery(self):
        with tempfile.TemporaryDirectory() as td:
            r=pathlib.Path(td);sdk=r/'sdk';ndk=r/'ndk';jdk=r/'jdk';suffix='.exe' if os.name=='nt' else ''
            for p in [sdk/'platforms',ndk/'build/cmake',ndk/'toolchains/llvm/prebuilt/host/bin',jdk/'bin']:p.mkdir(parents=True)
            (ndk/'build/cmake/android.toolchain.cmake').touch();readelf=ndk/'toolchains/llvm/prebuilt/host/bin'/('llvm-readelf'+suffix);readelf.touch();(jdk/'bin'/('java'+suffix)).touch()
            with patch.dict(os.environ,{'ANDROID_SDK_ROOT':str(sdk),'ANDROID_NDK_HOME':str(ndk),'JAVA_HOME':str(jdk)}):self.assertEqual(m.android_tools(),(sdk,ndk,jdk,readelf));readelf.unlink();self.assertRaises(RuntimeError,m.android_tools)
    def test_legacy_project_conversion(self):
        legacy=m.load('legacy',m.ANDROID/'Prepare-OpenUtauMobile-E10d2g.py');apple=m.load('apple',m.IOS/'Prepare-OpenUtauIos384.py')
        fixture='<Project><PropertyGroup><TargetFramework>net9.0</TargetFramework></PropertyGroup><ItemGroup><PackageReference Include="Microsoft.ML.OnnxRuntime" Version="1.0"/><PackageReference Include="Vortice.DXGI" Version="1.0"/></ItemGroup></Project>'
        a=legacy.project(fixture,True);i=apple.project_ios(fixture,True);self.assertIn('net10.0-android',a);self.assertIn('net10.0-ios',i);self.assertIn('1.23.2',a);self.assertNotIn('Vortice.DXGI',a)
        with self.assertRaises(ValueError):legacy.project(fixture.replace('net9.0','net8.0'),True)
class Bank(unittest.TestCase):
    def test_admission_and_reuse(self):
        with tempfile.TemporaryDirectory() as td:
            r=pathlib.Path(td);a,rec=bank_fixture(r);dest=m.stage_bank(a,rec,r/'core')
            self.assertEqual(dest,m.stage_bank(a,rec,r/'core'));self.assertEqual({p.name for p in dest.rglob('*') if p.is_file()},{'character.txt','oto.ini','a.wav'})
            (dest/'bank/a.wav').write_bytes(b'corrupt')
            with self.assertRaises(ValueError):m.stage_bank(a,rec,r/'core')
    def test_receipt_mismatch(self):
        with tempfile.TemporaryDirectory() as td:
            r=pathlib.Path(td);a,rec=bank_fixture(r);rec.write_text('{}')
            with self.assertRaises(ValueError):m.stage_bank(a,rec,r/'core')
            self.assertFalse((r/'core').exists())
    def test_traversal_rejected(self):
        with tempfile.TemporaryDirectory() as td:
            r=pathlib.Path(td);a,rec=bank_fixture(r)
            with zipfile.ZipFile(a,'a') as z:z.writestr('../bad.wav',b'bad')
            rec.write_text(json.dumps({'source':m.BANK_URL,'sha256':m.sha(a)}))
            with self.assertRaises(ValueError):m.stage_bank(a,rec,r/'core')
            self.assertEqual(list((r/'core/Singers').iterdir()),[])
class Score(unittest.TestCase):
    def fixture(self):
        return {'ppq':480,'tempos':[{'tick':0,'us':500000},{'tick':480,'us':1000000}],'programs':[0]*16,'notes':[{'id':1,'start':240,'length':240,'track':0,'channel':0,'pitch':60,'velocity':127,'lyric':'あ'},{'id':2,'start':600,'length':120,'track':0,'channel':0,'pitch':62,'velocity':64,'lyric':'い'}]}
    def test_tempo_and_rests(self):
        self.assertEqual(m.plan_from_midi(self.fixture(),0,0),[{'Length':240,'Pitch':60,'Lyric':'R','Intensity':0},{'Length':240,'Pitch':60,'Lyric':'あ','Intensity':100},{'Length':240,'Pitch':60,'Lyric':'R','Intensity':0},{'Length':240,'Pitch':62,'Lyric':'い','Intensity':50}])
    def test_reject_overlap_missing_lyrics_percussion(self):
        for changes in ({'start':300},{'lyric':''},{'pitch':10},{'length':1}):
            d=self.fixture();d['notes'][1].update(changes)
            with self.assertRaises(ValueError):m.plan_from_midi(d,0,0)
        with self.assertRaises(ValueError):m.plan_from_midi(self.fixture(),0,9)
class Wiring(unittest.TestCase):
    def test_legacy_render_and_new_score_contract(self):
        p=m.ANDROID/'MobileCoreE10d2g';host=(p/'AvsMobileCoreHostE10d2g.cs').read_text();render=(p/'AvsCoreRenderR128.cs').read_text();job=(p/'AvsMobileJob311.cs').read_text();score=(p/'AvsMobileScore311.cs').read_text()
        self.assertIn('Renderers.WORLDLINER',host);self.assertIn('part.PhonemesUpToDate',host);self.assertIn('RenderMixdown',render);self.assertIn('AvsMobileCoreHostE10d2g.RenderAsync',job);self.assertIn('CheckWave(wave);ct.ThrowIfCancellationRequested();File.Move(wave,output)',job);self.assertIn('testedRoot!=root',job);self.assertIn('CoreScore(',score);self.assertIn('ustx_version","0.7"',score)
        for prepare in (m.ANDROID/'Prepare-OpenUtauMobile-E10d2g.py',m.IOS/'Prepare-OpenUtauIos384.py'):
            self.assertIn('AvsMobileJob311.cs',prepare.read_text());self.assertIn('AvsMobileScore311.cs',prepare.read_text())
    def test_native_header_contract(self):
        p=m.ANDROID/'MobileCoreE10d2g';interop=(p/'AvsMobileInterop311.cs').read_text()
        for name in ('avs_openutau311_abi','avs_openutau311_call','avs_openutau311_cancel'):
            self.assertIn('EntryPoint="'+name+'"',interop);self.assertIn(name,(p/'avs_openutau311.h').read_text())
        cc=shutil.which('cc')
        if not cc:self.skipTest('host C compiler unavailable')
        with tempfile.TemporaryDirectory() as td:
            source=pathlib.Path(td)/'check.c';source.write_text('#include "avs_openutau311.h"\nint32_t (*job)(const void*,int32_t,void*,int32_t,void*,int32_t)=avs_openutau311_call;\n')
            subprocess.run([cc,'-std=c11','-Wall','-Werror','-I',str(p),'-c',str(source),'-o',str(pathlib.Path(td)/'check.o')],check=True)
    def test_existing_capability_not_falsely_enabled(self):
        self.assertIn('モバイルホスト未接続',(ROOT/'Flutter/lib/environment_setup.dart').read_text());self.assertIn('OpenUtauモバイル歌唱ホストは未接続',(ROOT/'Flutter/lib/midi_docks.dart').read_text())
        for name in ('Android','iOS'):self.assertIn('dawLegacyWorkerSupported=>false',(ROOT/'Adapters'/name/'native_library.dart').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
