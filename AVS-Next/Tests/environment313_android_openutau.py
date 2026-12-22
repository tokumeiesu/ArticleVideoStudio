"""Host ARM64 ELF/link/packaging tests. Fixture libraries are never released."""
import io, json, pathlib, shutil, subprocess, sys, tempfile, unittest, warnings, zipfile, xml.etree.ElementTree as ET
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'Tools'))
import android_openutau313 as a

class Project(unittest.TestCase):
    def test_foundation_retarget(self):
        legacy=a.prior.load('legacy313',a.prior.ANDROID/'Prepare-OpenUtauMobile-E10d2g.py')
        fixture='<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><TargetFrameworks>net9.0</TargetFrameworks></PropertyGroup><ItemGroup><PackageReference Include="Microsoft.ML.OnnxRuntime" Version="1.16.0"/><PackageReference Include="Microsoft.Maui.Essentials" Version="9.0.30"/><PackageReference Include="YamlDotNet" Version="15.1.2"/></ItemGroup></Project>'
        p=ET.fromstring(a.neutral_project(legacy.project(fixture,True),True));self.assertEqual(p.findtext('PropertyGroup/TargetFramework'),'net10.0');self.assertIsNone(p.find('PropertyGroup/SupportedOSPlatformVersion'));self.assertEqual({x.get('Include'):x.get('Version') for x in p.findall('ItemGroup/PackageReference')},{'Microsoft.ML.OnnxRuntime.Managed':'1.23.2','YamlDotNet':'15.1.2'})
        with self.assertRaises(ValueError):a.neutral_project(fixture,True)
        with self.assertRaises(ValueError):a.neutral_project(legacy.project(fixture,True).replace('1.23.2','1.99.0'),True)
    def test_project_uses_real_sources_and_worldline_link(self):
        p=ET.fromstring(a.project(ROOT,ROOT/a.WORLD));self.assertEqual(p.findtext('PropertyGroup/NativeLib'),'Shared');self.assertEqual(p.findtext('PropertyGroup/InvariantGlobalization'),'false');self.assertEqual({x.get('Include') for x in p.findall('ItemGroup/TrimmerRootAssembly')},{'OpenUtau.Core','OpenUtau.Plugin.Builtin','YamlDotNet','Newtonsoft.Json'});self.assertEqual(len(p.findall('ItemGroup/ProjectReference')),2);self.assertEqual(p.find('ItemGroup/DirectPInvoke').get('Include'),'avs_mobwl');self.assertIn('-Wl,-z,max-page-size=16384',[x.get('Include') for x in p.findall('ItemGroup/LinkerArg')])
    def test_non_linux_host_refusal(self):
        with tempfile.TemporaryDirectory() as td,patch.object(a.sys,'platform','win32'):
            p=pathlib.Path(td)/'out';self.assertRaises(RuntimeError,a.prepare,p);self.assertFalse(p.exists())
    def test_wiring(self):
        s=(ROOT/'Adapters/Android/build_adapter.py').read_text();self.assertIn('AVS_NEXT_OPENUTAU_ANDROID',s);self.assertIn("mobile_openutau315.prepare('android',ctx)",s);self.assertIn('android_openutau313.attach(candidate',s);self.assertIn('android_openutau313.verify_apk(z',s)
        self.assertIn('libavs_openutau.so',(ROOT/'Adapters/Android/native_library.dart').read_text());self.assertIn('RegisterBuiltin(typeof(', (a.prior.IOS/'AvsOpenUtau312Exports.cs').read_text())

@unittest.skipUnless(shutil.which('clang') and shutil.which('ld.lld') and shutil.which('readelf'),'ARM64 cross linker unavailable')
class ActualELF(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory();self.addCleanup(self.temp.cleanup);self.root=pathlib.Path(self.temp.name);self.stage=self.root/'candidate';self.stage.mkdir();self.tool=shutil.which('readelf')
        self.compile(self.stage/a.WORLD,'\n'.join('int '+n+'(void){return 1;}' for n in sorted(a.WORLD_ABI)))
        self.compile(self.stage/a.HOST,'extern int F0(void); int avs_openutau311_abi(void){return F0()+310;} int avs_openutau311_call(void){return -2;} void avs_openutau311_cancel(void){}',self.stage/a.WORLD)
        self.compile(self.stage/a.CRYPTO,'unsigned long OpenSSL_version_num(void){return 0x305000a0UL;} int EVP_sha256(void){return 1;} int EVP_DigestInit_ex(void){return 1;}')
        self.compile(self.stage/a.SSL,'extern int EVP_sha256(void); int SSL_CTX_new(void){return EVP_sha256();} int TLS_method(void){return 1;}',self.stage/a.CRYPTO)
        for n in a.NOTICES:(self.stage/n).write_text('TEST FIXTURE ONLY')
        (self.stage/a.RECEIPT).write_text(json.dumps(a.record(self.stage,self.tool)))
    def compile(self,p,code,*libs,align=16384,soname=None,target='aarch64-linux-android26',extra=()):
        src=self.root/(p.name+'.c');src.write_text(code)
        subprocess.run(['clang','--target='+target,'-fuse-ld=lld','-nostdlib','-shared','-fPIC','-Wl,--no-undefined','-Wl,-z,max-page-size='+str(align),'-Wl,-soname,'+(soname or p.name),str(src),*map(str,libs),*extra,'-o',str(p)],check=True,capture_output=True)
    def test_actual_arm64_elf_and_receipt(self):
        r=a.verify(self.stage,self.tool);self.assertFalse(r['runtimeVerified']);self.assertEqual(r['abi'],311);self.assertEqual(len(r['files']),7)
    def test_bad_abi_and_alignment(self):
        p=self.root/a.HOST
        for align,code in [(4096,'extern int F0(void);int avs_openutau311_abi(void){return F0();}int avs_openutau311_call(void){return 1;}void avs_openutau311_cancel(void){}'),(16384,'extern int F0(void);int other(void){return F0();}')]:
            self.compile(p,code,self.stage/a.WORLD,align=align);self.assertRaises((RuntimeError,ValueError),a.inspect,self.tool,p,a.HOST)
    def test_unlinked_worldline_and_wrong_soname(self):
        p=self.root/a.HOST;code='int avs_openutau311_abi(void){return 311;}int avs_openutau311_call(void){return 1;}void avs_openutau311_cancel(void){}'
        self.compile(p,code);self.assertRaises(ValueError,a.inspect,self.tool,p,a.HOST)
        self.compile(p,code,soname='wrong.so');self.assertRaises(ValueError,a.inspect,self.tool,p,a.HOST)
    def test_extra_dependency_and_rpath(self):
        dep=self.root/'libunknown.so';self.compile(dep,'int unknown(void){return 1;}')
        p=self.root/a.HOST;code='extern int F0(void);extern int unknown(void);int avs_openutau311_abi(void){return F0()+unknown();}int avs_openutau311_call(void){return 1;}void avs_openutau311_cancel(void){}'
        self.compile(p,code,self.stage/a.WORLD,dep);self.assertRaises(ValueError,a.inspect,self.tool,p,a.HOST)
        code=code.replace('+unknown()','');self.compile(p,code,self.stage/a.WORLD,extra=('-Wl,-rpath,/tmp/test',));self.assertRaises(ValueError,a.inspect,self.tool,p,a.HOST)
    def test_receipt_and_license_tamper(self):
        (self.stage/a.NOTICES[0]).write_text('changed');self.assertRaises(ValueError,a.verify,self.stage,self.tool)
    def runner(self,kts=True):
        app=self.root/('appK' if kts else 'appG');base=app/'android/app';base.mkdir(parents=True);g=base/('build.gradle.kts' if kts else 'build.gradle');g.write_text('android {}\n');return app,g
    def apk(self,app,replace=None,duplicate=False,extra_abi=False):
        buf=io.BytesIO();base=app/'android/app/src/main';replace=replace or {}
        with zipfile.ZipFile(buf,'w') as z:
            for p in (base/'jniLibs').rglob('*.so'):
                n='lib/'+p.relative_to(base/'jniLibs').as_posix();z.writestr(n,replace.get(n,p.read_bytes()))
            for p in (base/'assets').iterdir():
                n='assets/'+p.name;z.writestr(n,replace.get(n,p.read_bytes()))
            if duplicate:
                with warnings.catch_warnings():warnings.simplefilter('ignore');z.writestr('lib/arm64-v8a/'+a.HOST,b'bad')
            if extra_abi:z.writestr('lib/x86_64/'+a.HOST,b'bad')
        return zipfile.ZipFile(buf)
    def test_attach_and_apk_both_gradle_forms(self):
        for kts in (True,False):
            app,g=self.runner(kts);a.attach(self.stage,app,self.tool);self.assertIn('keepDebugSymbols',g.read_text());self.assertIn(a.WORLD,g.read_text());self.assertRaises(ValueError,a.attach,self.stage,app,self.tool)
            with self.apk(app) as z:self.assertFalse(a.verify_apk(z,self.stage,self.tool)['runtimeVerified'])
    def test_apk_tamper_duplicate_other_abi(self):
        app,g=self.runner();a.attach(self.stage,app,self.tool)
        for kw in ({'replace':{'lib/arm64-v8a/'+a.HOST:b'bad'}},{'duplicate':True},{'extra_abi':True},{'replace':{'assets/'+a.RECEIPT:b'bad'}}):
            with self.apk(app,**kw) as z:self.assertRaises(ValueError,a.verify_apk,z,self.stage,self.tool)
    def test_attachment_rollback(self):
        app,g=self.runner();old=g.read_bytes();copy=shutil.copy2
        def fail(src,dst,*args,**kwargs):
            if pathlib.Path(src).name==a.WORLD:raise OSError('fixture disk failure')
            return copy(src,dst,*args,**kwargs)
        with patch.object(a.shutil,'copy2',fail):self.assertRaises(OSError,a.attach,self.stage,app,self.tool)
        self.assertEqual(g.read_bytes(),old);self.assertFalse(list((app/'android/app/src/main').rglob('*.so')))

if __name__=='__main__':unittest.main(verbosity=2)
