"""Host filesystem/real ARM64 fixture checks. No real OpenUtau synthesis."""
import json,os,pathlib,runpy,shutil,subprocess,sys,tempfile,unittest
from types import SimpleNamespace
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'Tools'))
import openutau_cache316 as c
import mobile_openutau315 as m
import android_openutau313 as a
import ios_openutau312 as i

class Cache(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=pathlib.Path(self.tmp.name).resolve();self.cache=self.root/'cache';self.ident={'target':'android','source':'test','tools':'fixture','abi':311};self.calls=0
        p=patch.object(c,'identity',side_effect=lambda t:dict(self.ident,target=t));p.start();self.addCleanup(p.stop)
    def build(self,p):
        self.calls+=1;p.mkdir();[(p/n).write_text(n) for n in c.expected('android')]
    def verify(self,p):
        for n in c.expected('android'):
            if (p/n).read_text()!=n:raise ValueError('fixture bytes invalid')
        return {'runtimeVerified':False}
    def run_cache(self,name):return c.reuse('android',self.root/name,self.build,self.verify,self.cache)
    def entries(self):return list(self.cache.glob('android/*/entry-*'))
    def test_hit_isolated_copy(self):
        self.run_cache('first');self.run_cache('second');self.assertEqual(self.calls,1);self.assertEqual(len(self.entries()),1)
        (self.root/'first'/a.HOST).write_text('modified build work');self.run_cache('third');self.assertEqual(self.calls,1);self.assertEqual((self.root/'third'/a.HOST).read_text(),a.HOST)
        self.assertFalse(os.path.samefile(self.entries()[0]/'candidate'/a.HOST,self.root/'third'/a.HOST))
    def test_corruption_rebuild_retains_bad_generation(self):
        self.run_cache('first');entry=self.entries()[0];(entry/'candidate'/a.HOST).write_text('corrupt');self.run_cache('second');self.assertEqual(self.calls,2);self.assertEqual(len(self.entries()),2);self.assertEqual((entry/'candidate'/a.HOST).read_text(),'corrupt');self.run_cache('third');self.assertEqual(self.calls,2)
    def test_notice_and_receipt_hashes(self):
        self.run_cache('first');entry=self.entries()[0];(entry/'candidate'/a.NOTICES[0]).write_text('tampered');self.run_cache('second');self.assertEqual(self.calls,2)
        for entry in self.entries():
            r=json.loads((entry/'receipt.json').read_text());r['runtimeVerified']=True;(entry/'receipt.json').write_text(json.dumps(r))
        self.run_cache('third');self.assertEqual(self.calls,3)
    def test_cache_rejects_symlink_extra_file_and_bad_identity(self):
        self.run_cache('first');entry=self.entries()[0];(entry/'candidate'/'extra').write_text('not expected');self.run_cache('second');self.assertEqual(self.calls,2)
        for entry in self.entries():
            p=entry/'candidate'/a.HOST;p.unlink();p.symlink_to(self.root/'first'/a.HOST)
        self.run_cache('third');self.assertEqual(self.calls,3)
        self.ident['tools']='different compiler';self.run_cache('fourth');self.assertEqual(self.calls,4)
    def test_new_source_and_target_keys(self):
        self.run_cache('first');self.ident['source']='changed';self.run_cache('second');self.assertEqual(self.calls,2);self.assertEqual(len({p.parent for p in self.entries()}),2)
        self.assertNotEqual(c.digest(dict(self.ident,target='ios')),c.digest(self.ident))
    def test_identity_changes_mid_build_no_publish(self):
        def build(p):self.build(p);self.ident['tools']='changed during compile'
        self.assertFalse(c.reuse('android',self.root/'out',build,self.verify,self.cache)['runtimeVerified']);self.assertEqual(self.entries(),[])
    def test_build_failure_not_cached(self):
        def fail(p):p.mkdir();raise RuntimeError('compile error')
        with self.assertRaisesRegex(RuntimeError,'compile error'):c.reuse('android',self.root/'failed',fail,self.verify,self.cache)
        self.assertEqual(self.entries(),[])
    def test_failed_native_verification_not_cached(self):
        with self.assertRaises(ValueError):c.reuse('android',self.root/'out',self.build,lambda p:(_ for _ in ()).throw(ValueError('ABI mismatch')),self.cache)
        self.assertEqual(self.entries(),[])
    def test_failed_cache_publication_does_not_hide_valid_build(self):
        real=pathlib.Path.rename
        def fail(p,d):
            if pathlib.Path(d).name.startswith('entry-'):raise OSError('disk unavailable')
            return real(p,d)
        with patch.object(pathlib.Path,'rename',fail):self.run_cache('first')
        self.assertEqual(self.entries(),[]);self.verify(self.root/'first')
    def test_interrupted_stage_ignored(self):
        bucket=self.cache/'android'/c.digest(self.ident);bucket.mkdir(parents=True);(bucket/'avs-ou316-stage-killed').mkdir();(bucket/'avs-ou316-stage-killed'/'entry').mkdir()
        self.run_cache('first');self.assertEqual(self.calls,1);self.run_cache('second');self.assertEqual(self.calls,1)
    def test_cache_unavailable_builds_fresh_without_touching_link(self):
        external=self.root/'other';external.mkdir();self.cache.symlink_to(external,target_is_directory=True);self.run_cache('first');self.assertEqual(list(external.iterdir()),[]);self.verify(self.root/'first')
    def test_collision_and_disabled(self):
        self.run_cache('first');self.assertRaises(ValueError,self.run_cache,'first');c.reuse('android',self.root/'second',self.build,self.verify,None);self.assertEqual(self.calls,2)
    def test_actual_arm64_fixture_cache_and_native_reinspection(self):
        if not all(shutil.which(n) for n in ('clang','ld.lld','readelf')):self.skipTest('cross linker unavailable')
        fixture=runpy.run_path(str(ROOT/'Tests/environment313_android_openutau.py'))['ActualELF']('test_actual_arm64_elf_and_receipt');self.addCleanup(fixture.doCleanups);fixture.setUp()
        def build(p):self.calls+=1;shutil.copytree(fixture.stage,p)
        verify=lambda p:a.verify(p,fixture.tool)
        for n in ('first','second'):self.assertFalse(c.reuse('android',self.root/n,build,verify,self.cache)['runtimeVerified'])
        self.assertEqual(self.calls,1)
        # Even with a matching outer hash receipt, native ABI validation is required.
        entry=self.entries()[0];(entry/'candidate'/a.HOST).write_bytes(b'bad ELF');r=json.loads((entry/'receipt.json').read_text());r['files'][a.HOST]=a.prior.sha(entry/'candidate'/a.HOST);(entry/'receipt.json').write_text(json.dumps(r))
        self.assertFalse(c.reuse('android',self.root/'third',build,verify,self.cache)['runtimeVerified']);self.assertEqual(self.calls,2)
    def test_ios_mock_framework_metadata_and_notice_rechecked(self):
        f=runpy.run_path(str(ROOT/'Tests/environment312_openutau_host.py'))
        def build(p):self.calls+=1;p.mkdir();f['candidate'](p)
        verify=lambda p:i.verify(p,capture_fn=f['fake_capture'])
        for n in ('first','second'):self.assertFalse(c.reuse('ios',self.root/n,build,verify,self.cache)['runtimeVerified'])
        self.assertEqual(self.calls,1);entry=next(self.cache.glob('ios/*/entry-*'));p=entry/'candidate/Frameworks/AvsOpenUtau.framework/Info.plist';p.write_bytes(p.read_bytes()+b' ')
        c.reuse('ios',self.root/'third',build,verify,self.cache);self.assertEqual(self.calls,2)

class Archives(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=pathlib.Path(self.tmp.name).resolve();self.cache=self.root/'archives';self.cache.mkdir();self.legacy=c.prior.load('worldline_download316',c.prior.ANDROID/'Build-Worldline-E10d2e.py');self.payload=b'fixed dependency bytes';self.digest=__import__('hashlib').sha256(self.payload).hexdigest();self.file=self.cache/(self.digest+'.zip')
    def response(self,data):return __import__('io').BytesIO(data)
    def test_original_fixed_download_reuse_and_repair(self):
        with patch.object(self.legacy.urllib.request,'urlopen',side_effect=lambda *a,**kw:self.response(self.payload)) as net:
            self.assertEqual(self.legacy.download(self.cache,'https://example.invalid/test.zip',self.digest),self.file);self.legacy.download(self.cache,'https://example.invalid/test.zip',self.digest);self.assertEqual(net.call_count,1)
            self.file.write_bytes(b'bad');self.legacy.download(self.cache,'https://example.invalid/test.zip',self.digest);self.assertEqual(net.call_count,2);self.assertEqual(self.file.read_bytes(),self.payload)
    def test_failed_hash_preserves_old_and_removes_partial(self):
        self.file.write_bytes(b'old corrupt bytes')
        with patch.object(self.legacy.urllib.request,'urlopen',return_value=self.response(b'wrong')):
            with self.assertRaisesRegex(ValueError,'SHA256 mismatch'):self.legacy.download(self.cache,'https://example.invalid/test.zip',self.digest)
        self.assertEqual(self.file.read_bytes(),b'old corrupt bytes');self.assertEqual(list(self.cache.iterdir()),[self.file])
    def test_symlink_and_invalid_digest_rejected_before_network(self):
        other=self.root/'other';other.write_bytes(self.payload);self.file.symlink_to(other)
        with patch.object(self.legacy.urllib.request,'urlopen',side_effect=AssertionError('network')):
            self.assertRaises(ValueError,self.legacy.download,self.cache,'https://example.invalid/a',self.digest);self.assertRaises(ValueError,self.legacy.download,self.cache,'https://example.invalid/a','../bad')
        self.assertEqual(other.read_bytes(),self.payload)
    def test_archive_storage_separate_from_build_scratch(self):
        dest=self.root/'native-build/candidate';dest.parent.mkdir();calls=[]
        def build(p,archive_cache=None):calls.append((p,archive_cache));return 'ok'
        self.assertEqual(c.build_with_archives(build,dest,self.root/'portable'),'ok');self.assertEqual(calls,[(dest,self.root/'portable/archives')]);self.assertTrue(calls[0][1].is_dir())
        self.assertNotIn(dest.parent,calls[0][1].parents)
        for rel,needle in [('Adapters/Android/BuildSupport/Build-MobileWorldline-Fix12.py','dir=cache'),('Adapters/iOS/BuildSupport/Prepare-OpenUtauIos384.py','dir=cache')]:
            text=(ROOT/rel).read_text();self.assertIn(needle,text);self.assertIn('common.download(archive_cache,',text)
    def test_failed_download_does_not_restart_without_cache(self):
        calls=[]
        def build(p,archive_cache=None):calls.append(archive_cache);raise RuntimeError('network failed')
        with self.assertRaisesRegex(RuntimeError,'network failed'):c.build_with_archives(build,self.root/'dest',self.root/'portable')
        self.assertEqual(calls,[self.root/'portable/archives'])

class Routing(unittest.TestCase):
    def test_manager_layout_and_explicit_disable(self):
        with tempfile.TemporaryDirectory() as td,patch.dict(os.environ,{},clear=True):
            p=pathlib.Path(td).resolve();(p/'UniversalManager').mkdir();root=p/'AVS-Next-Releases/Build-test/android/Source';root.mkdir(parents=True)
            self.assertEqual(c.home(root),p/'UniversalManager/Toolchains/Next/OpenUtau316');self.assertIsNone(c.home(p/'standalone'))
            os.environ['AVS_NEXT_OPENUTAU_CACHE']='0';self.assertIsNone(c.home(root));os.environ['AVS_NEXT_OPENUTAU_CACHE']='auto';os.environ['AVS_NEXT_OPENUTAU_CACHE_ROOT']=str(root/'bad');self.assertRaises(ValueError,c.home,root)
    def test_source_hashes_include_legacy_and_abi(self):
        files=c.source_files();self.assertIn('Adapters/Android/BuildSupport/MobileCoreE10d2g/AvsCoreRenderR128.cs',files);self.assertIn('Adapters/iOS/BuildSupport/AvsOpenUtau312Exports.cs',files);self.assertEqual(len(files['Tools/android_openutau313.py']),64)
    def test_wsl_passes_cache_and_revalidates_on_windows(self):
        with tempfile.TemporaryDirectory() as td,patch.dict(os.environ,{},clear=True):
            p=pathlib.Path(td);calls=[];ctx=SimpleNamespace(work=p,run=lambda *args:calls.append(args))
            with patch.object(m.sys,'platform','win32'),patch.object(m,'wsl_prefix',return_value=['wsl.exe','--exec']),patch.object(m,'wpath',side_effect=['/mnt/c/AVS/Tools/mobile_openutau315.py','/mnt/c/work','/mnt/c/cache space']),patch.object(m,'wsl_probe',return_value=[]),patch.object(c,'home',return_value=p/'cache'),patch.object(m.prior,'android_tools',return_value=(None,None,None,'readelf.exe')),patch.object(a,'verify') as v:
                out=m.prepare('android',ctx);v.assert_called_once_with(out,'readelf.exe')
            self.assertEqual(calls[0][-3:],('/mnt/c/work/OpenUtau313','--cache-root','/mnt/c/cache space'))
    def test_native_linux_sdk_discovery_and_cache_route(self):
        with tempfile.TemporaryDirectory() as td,patch.dict(os.environ,{},clear=True):
            p=pathlib.Path(td);ctx=SimpleNamespace(work=p);cache=p/'cache'
            with patch.object(m.sys,'platform','linux'),patch.object(m,'discover_linux_sdk') as discover,patch.object(m,'probe',return_value=[]),patch.object(c,'home',return_value=cache),patch.object(m.prior,'android_tools',return_value=(None,None,None,'readelf')),patch.object(c,'reuse') as reuse:
                out=m.prepare('android',ctx);discover.assert_called_once();self.assertEqual(reuse.call_args.args[0:2],('android',out));self.assertEqual(reuse.call_args.args[-1],cache)
    def test_real_identity_uses_tool_bytes_and_sdk_versions(self):
        with tempfile.TemporaryDirectory() as td,patch.dict(os.environ,{},clear=True):
            root=pathlib.Path(td).resolve();sdk=root/'sdk';ndk=sdk/'ndk';jdk=root/'jdk';tools=ndk/'bin';cmake=sdk/'cmake/3.22.1/bin';dotnet=root/'dotnet';git=root/'git'
            files=[dotnet,git,root/'perl',root/'make',ndk/'source.properties',ndk/'build/cmake/android.toolchain.cmake',jdk/'bin/java',cmake/'cmake',cmake/'ninja',*(tools/n for n in ('clang','ld.lld','llvm-readelf','llvm-strip'))]
            for f in files:f.parent.mkdir(parents=True,exist_ok=True);f.write_text(f.name)
            with patch.object(c,'executable',side_effect=lambda n:{'dotnet':dotnet,'git':git,'perl':root/'perl','make':root/'make'}[n]),patch.object(c,'capture',return_value='10.0.401'),patch.object(c.prior,'android_tools',return_value=(sdk,ndk,jdk,tools/'llvm-readelf')):
                first=c.identity('android');(tools/'clang').write_text('updated clang');second=c.identity('android');self.assertNotEqual(first['tools'],second['tools']);self.assertEqual(first['source'],second['source']);self.assertEqual(first['abi'],311)
                os.environ['CFLAGS']='-O0';self.assertNotEqual(c.identity('android')['environment'],second['environment'])
    def test_wsl_cache_unavailable_still_builds_and_verifies(self):
        with tempfile.TemporaryDirectory() as td,patch.dict(os.environ,{},clear=True):
            p=pathlib.Path(td);calls=[];ctx=SimpleNamespace(work=p,run=lambda *args:calls.append(args))
            with patch.object(m.sys,'platform','win32'),patch.object(m,'wsl_prefix',return_value=['wsl.exe','--exec']),patch.object(m,'wpath',side_effect=['/mnt/c/script','/mnt/c/work']),patch.object(m,'wsl_probe',return_value=[]),patch.object(c,'home',return_value=p/'cache'),patch.object(c,'directory',side_effect=OSError('read-only')),patch.object(m.prior,'android_tools',return_value=(None,None,None,'readelf.exe')),patch.object(a,'verify') as v:
                out=m.prepare('android',ctx);v.assert_called_once_with(out,'readelf.exe')
            self.assertEqual(calls[0][-1],'--no-cache')
    def test_module_isolation(self):self.assertIn("'openutau_cache316'",(ROOT/'Tools/build.py').read_text())

if __name__=='__main__':unittest.main(verbosity=2)
