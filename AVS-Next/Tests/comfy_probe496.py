"""Host tests: real CPython C extension import, JNI bridge and structural iPhoneOS Mach-O staging.
Android service, Android linker, iOS code signing/device runtime are not exercised.
"""
import importlib.util,json,os,shutil,struct,subprocess,sys,tempfile,unittest,zipfile
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/embedded_python'
sys.path[:0]=[str(ASSETS),str(ASSETS/'Packaging-E11c-25.0.zip'),str(ROOT/'Adapters/iOS')]
import comfy_probe496 as p
import ios_native496 as ios
import ios_python_bundle as legacy
spec=importlib.util.spec_from_file_location('fixture495',Path(__file__).with_name('comfy_native495.py'));f=importlib.util.module_from_spec(spec);spec.loader.exec_module(f)

class ProbePlanTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        f.ClosureTests.setUpClass();cls.addClassCleanup(f.ClosureTests.doClassCleanups)
    def setUp(self):
        self.fixture=f.ClosureTests();self.fixture.setUp();self.addCleanup(self.fixture.doCleanups)
        self.req=self.fixture.req
    def test_plan_no_import(self):
        r=self.fixture.apply();plan=p.plan496(self.req);a=plan['approval'];self.assertEqual(a['id'],r['id']);self.assertEqual(a['modules'],['native_helper','torch']);self.assertFalse(plan['executed']);self.assertNotIn('torch',sys.modules)
    def test_no_android_no_execution(self):
        self.fixture.apply();a=p.plan496(self.req)['approval']
        with self.assertRaisesRegex(ValueError,'only on Android'):p.probe496(dict(self.req,approval=a,disposable_process=True))
    def test_disposable_and_exact_approval_required(self):
        self.fixture.apply();a=p.plan496(self.req)['approval']
        with patch.object(p,'snapshot496',return_value=p.snapshot496(self.req)),patch.object(p.sys,'platform','android'):
            with self.assertRaisesRegex(ValueError,'dedicated'):p.probe496(dict(self.req,approval=a))
            with self.assertRaisesRegex(ValueError,'approval'):p.probe496(dict(self.req,approval=dict(a,id='0'*64),disposable_process=True))
    def test_modified_tree(self):
        r=self.fixture.apply();site=self.fixture.fixture.fixture.candidate/'mobile-closure495'/r['id']/'site';(site/'torch/__init__.py').write_text('pass')
        with self.assertRaisesRegex(ValueError,'altered|changed'):p.plan496(self.req)
    def test_ios_lock(self):
        with patch.object(f.c,'target494',return_value=f.f.IOS):
            self.req['catalog']={};self.req['releases']={};self.fixture.add('torch','2.5',native=True,tag='cp315-cp315-ios_16_0_arm64_iphoneos')
            r=self.fixture.apply();plan=p.plan496(self.req);self.assertEqual(plan['ios_lock']['closure_id'],r['id']);self.assertEqual(plan['ios_lock']['wheels'][0]['name'],'torch');self.assertFalse(plan['executed'])
    def test_concat_dispatch(self):
        code='\n'.join((ASSETS/n).read_text() for n in ('comfy_source480.py','comfy_frontend481.py','comfy_mobile492.py','comfy_mobile493.py','comfy_native494.py','comfy_native495.py','comfy_probe496.py'));self.assertLess(len(code.encode()),100000);ns={};exec(code,ns)
        self.fixture.apply();ns['target494']=lambda:f.f.ANDROID;ns['bundled_sites492']=lambda:[self.fixture.fixture.fixture.site]
        result=json.loads(ns['dispatch'](json.dumps(dict(self.req,op='mobile_probe_plan496'))));self.assertTrue(result['ok'],result);self.assertEqual(result['recipe'],p.plan496(self.req))

class NativeHostTests(unittest.TestCase):
    def test_real_cpython_extension_import_and_report(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);source=root/'ext.c';source.write_text('#include <Python.h>\nstatic struct PyModuleDef mod={PyModuleDef_HEAD_INIT,"avs_probe_test496",0,-1,0};\nPyMODINIT_FUNC PyInit_avs_probe_test496(void){return PyModule_Create(&mod);}\n')
            import sysconfig
            dest=root/('avs_probe_test496'+sysconfig.get_config_var('EXT_SUFFIX'))
            subprocess.run(['cc','-shared','-fPIC','-I'+sysconfig.get_path('include'),str(source),'-o',str(dest)],check=True)
            (root/'bad_probe496.py').write_text('raise ImportError("fixture failure")')
            old=list(sys.path)
            try:
                result=p.imports496(['avs_probe_test496','bad_probe496'],[root]);self.assertEqual(result['native_extensions'],['avs_probe_test496']);self.assertTrue(result['imports'][0]['import_ok']);self.assertFalse(result['imports'][1]['import_ok']);self.assertFalse(result['all_imports_ok']);self.assertEqual(sys.path,old)
            finally:sys.modules.pop('avs_probe_test496',None);sys.modules.pop('bad_probe496',None)
    def test_shadow_origin_rejected(self):
        with tempfile.TemporaryDirectory() as t:
            r=p.imports496(['json'],[Path(t)]);self.assertFalse(r['imports'][0]['import_ok'])
    def test_jni_actual_bridge(self):
        javac=shutil.which('javac');self.assertIsNotNone(javac);jdk=Path(javac).resolve().parents[1];home=Path(sys.base_prefix)
        with tempfile.TemporaryDirectory() as t:
            t=Path(t);env=dict(os.environ,LD_LIBRARY_PATH=str(t));lib=t/'libavs_python_validation.so';jni=t/'libavs_comfy_probe496.so';import sysconfig
            subprocess.run(['cc','-shared','-fPIC','-I'+sysconfig.get_path('include'),str(ROOT/'Core/embedded_python/bridge.c'),'-lpython'+sysconfig.get_python_version(),'-o',str(lib)],check=True)
            subprocess.run(['cc','-shared','-fPIC','-I'+str(jdk/'include'),'-I'+str(jdk/'include/linux'),'-DAVS_JNI_CLASS="Probe496"',str(ROOT/'Adapters/Android/AvsComfyProbe496.c'),'-L'+str(t),'-lavs_python_validation','-o',str(jni)],check=True)
            (t/'Probe496.java').write_text('import java.nio.charset.StandardCharsets; class Probe496 { private native byte[] runNative(byte[] h,byte[] s,byte[] r); public static void main(String[] args){ System.loadLibrary("avs_comfy_probe496"); var p=new Probe496(); var result=p.runNative(args[0].getBytes(StandardCharsets.UTF_8),"def dispatch(s): return s".getBytes(StandardCharsets.UTF_8),"hello 日本語".getBytes(StandardCharsets.UTF_8)); if(result==null||!new String(result,StandardCharsets.UTF_8).equals("hello 日本語"))throw new RuntimeException("JNI mismatch"); if(p.runNative(new byte[]{0},new byte[]{1},new byte[]{1})!=null)throw new RuntimeException("NUL accepted"); }}')
            subprocess.run([javac,str(t/'Probe496.java')],check=True)
            subprocess.run([str(jdk/'bin/java'),'-Djava.library.path='+str(t),'-cp',str(t),'Probe496',str(home)],env=env,check=True,timeout=30)

class IosStageTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        # Host LLD lacks iOS linking. Use a structural device MH_DYLIB header
        # fixture, not a linkable or signed executable.
        cls.image=struct.pack('<8I',0xfeedfacf,0x100000c,0,6,1,24,0,0)+struct.pack('<6I',0x32,24,2,0x100000,0x100000,0)
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup);self.root=Path(self.tmp.name);self.stage=self.root/'stage';self.std=self.stage/'python/lib/python3.15';self.std.mkdir(parents=True);(self.stage/'Frameworks').mkdir()
    def wheel(self,tag='cp315-cp315-ios_16_0_arm64_iphoneos',extra=(),image=None):
        fn='test_native-1.0-'+tag+'.whl';p=self.root/fn
        with zipfile.ZipFile(p,'w') as z:
            z.writestr('test_native/__init__.py','pass');z.writestr('test_native/_native.cpython-315-ios.so',image or self.image);z.writestr('test_native-1.0.dist-info/METADATA','Name: test-native\nVersion: 1.0\n');z.writestr('test_native-1.0.dist-info/WHEEL','Wheel-Version: 1.0\nRoot-Is-Purelib: false\nTag: '+tag+'\n')
            for path,data in extra:z.writestr(path,data)
        w=dict(name='test-native',version='1.0',filename=fn,size=p.stat().st_size,sha256=legacy.digest(p),url='https://files.pythonhosted.org/packages/a/'+fn)
        lock=dict(schema=1,commit='a'*40,closure_id='b'*64,target=dict(os='ios',arch='arm64_iphoneos',minimum=[16,0],python=[3,15],abi='cp315',python_full_version=legacy.VERSION),wheels=[w],blockers=[])
        return p,w,lock
    def test_device_macho_fixture_framework_marker(self):
        p,w,lock=self.wheel();self.assertEqual(ios.validate_lock(lock,ASSETS),[w]);self.assertEqual(ios.acquire(w,self.root),p)
        checked=[];r=ios.stage_wheel(self.stage,w,p,ASSETS,lambda path,name:checked.append(name));self.assertEqual(checked,['_native']);self.assertEqual(r['extensions'],['test_native._native']);fw=self.stage/'Frameworks/test_native._native.framework';marker=self.std/'test_native/_native.cpython-315-ios.fwork';self.assertEqual(marker.read_text(),'Frameworks/test_native._native.framework/test_native._native');self.assertEqual((fw/'test_native._native.origin').read_text(),marker.relative_to(self.stage).as_posix());self.assertFalse((self.std/'test_native/_native.cpython-315-ios.so').exists());self.assertEqual(ios.ditto.verify_bundle(self.stage)['status'],'PASS')
    def test_wrong_target_and_hash(self):
        p,w,lock=self.wheel('cp315-cp315-ios_16_0_arm64_iphonesimulator')
        with self.assertRaisesRegex(ValueError,'not compatible'):ios.validate_lock(lock,ASSETS)
        p,w,lock=self.wheel();p.write_bytes(b'bad')
        with self.assertRaisesRegex(ValueError,'hash'):ios.acquire(w,self.root)
    def test_path_and_shadow_rejected(self):
        p,w,_=self.wheel(extra=[('../escape.py','pass')])
        with self.assertRaisesRegex(ValueError,'unsafe'):ios.stage_wheel(self.stage,w,p,ASSETS,lambda *_:None)
        p,w,_=self.wheel();(self.std/'test_native').mkdir()
        with self.assertRaisesRegex(ValueError,'conflicting'):ios.stage_wheel(self.stage,w,p,ASSETS,lambda *_:None)
    def test_invalid_macho_rejected(self):
        p,w,_=self.wheel(image=b'not a Mach-O')
        with self.assertRaises(ValueError):ios.stage_wheel(self.stage,w,p,ASSETS,lambda *_:None)

class AdapterTests(unittest.TestCase):
    def test_android_runner_and_manifest(self):
        spec=importlib.util.spec_from_file_location('android496',ROOT/'Adapters/Android/build_adapter.py');a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
        with tempfile.TemporaryDirectory() as d:
            d=Path(d);m=d/'android/app/src/main/AndroidManifest.xml';m.parent.mkdir(parents=True);m.write_text('<manifest xmlns:android="http://schemas.android.com/apk/res/android"><application/></manifest>')
            a.enable_local_speech(d);a.enable_local_speech(d);tree=a.ET.parse(m);ns='{http://schemas.android.com/apk/res/android}';services=[s for s in tree.findall('application/service') if s.get(ns+'name')=='.AvsComfyProbeService496'];self.assertEqual(len(services),1);self.assertEqual(services[0].get(ns+'process'),':avs_comfy_probe496');self.assertEqual(services[0].get(ns+'exported'),'false')
            kt=d/'android/app/src/main/kotlin/MainActivity.kt';kt.parent.mkdir();kt.write_text('package org.test.avs\nclass MainActivity : FlutterActivity() {}\n');a.install_studio_adjacent(d);first=kt.read_text();self.assertIn('comfyProbe496 = AvsComfyProbe496',first);a.install_studio_adjacent(d);self.assertEqual(kt.read_text(),first);self.assertTrue(kt.with_name('AvsComfyProbe496.kt').exists())

if __name__=='__main__':unittest.main(verbosity=2)
