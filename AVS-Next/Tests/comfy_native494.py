"""Native candidates: actual cross-linked ARM64 ELF fixture, no device execution."""
import importlib.util,json,os,shutil,struct,subprocess,sys,tempfile,unittest,zipfile
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/embedded_python'
sys.path[:0]=[str(ASSETS),str(ASSETS/'Packaging-E11c-25.0.zip')]
import comfy_native494 as n
spec=importlib.util.spec_from_file_location('fixture494',Path(__file__).with_name('comfy_mobile493.py'));m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
ANDROID=dict(os='android',arch='arm64_v8a',api=26,python=[3,14],abi='cp314',python_full_version='3.14.10',policy='archive-only')
IOS=dict(os='ios',arch='arm64_iphoneos',minimum=[16,0],python=[3,15],abi='cp315',python_full_version='3.15.0',policy='signed-build-required')

class NativeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp=tempfile.TemporaryDirectory();cls.addClassCleanup(cls.temp.cleanup)
        root=Path(cls.temp.name);src=root/'test.c';src.write_text('int avs_native_fixture(void){return 494;}')
        clang=shutil.which('clang')
        if not clang:raise unittest.SkipTest('clang unavailable')
        p=root/'native.so';subprocess.run([clang,'--target=aarch64-linux-android26','-fuse-ld=lld','-nostdlib','-shared','-fPIC','-Wl,-z,max-page-size=16384',str(src),'-o',str(p)],check=True,capture_output=True);cls.elf=p.read_bytes()
    def setUp(self):
        self.fixture=m.MobileDependencyTests();self.fixture.setUp();self.addCleanup(self.fixture.doCleanups);self.fixture.apply()
        self.req=dict(self.fixture.req);self.stage=self.fixture.candidate/'.native-download-test';self.stage.mkdir();self.req['stage']=self.stage.name
        self.target=patch.object(n,'target494',return_value=ANDROID);self.target.start();self.addCleanup(self.target.stop)
        self.req['catalog']={'torch':self.catalog(self.make())}
    def make(self,tag='cp314-cp314-android_26_arm64_v8a',binary=None,extra=(),metadata_name='torch',version='2.5'):
        fn=f'torch-{version}-{tag}.whl';p=self.stage/fn;dist=f'torch-{version}.dist-info/'
        with zipfile.ZipFile(p,'w') as z:
            z.writestr('torch/native.so',self.elf if binary is None else binary)
            z.writestr('torch/__init__.py','raise RuntimeError("must never execute")')
            z.writestr(dist+'METADATA',f'Name: {metadata_name}\nVersion: {version}\nRequires-Dist: native-helper>=1\n')
            z.writestr(dist+'WHEEL',f'Wheel-Version: 1.0\nRoot-Is-Purelib: false\nTag: {tag}\n')
            for name,data in extra:z.writestr(name,data)
        return dict(filename=fn,size=p.stat().st_size,digests={'sha256':n.digest(p)},url='https://files.pythonhosted.org/packages/a/'+fn,packagetype='bdist_wheel',yanked=False,requires_python='>=3')
    def catalog(self,*files):
        releases={}
        for f in files:releases.setdefault(str(n.parse_wheel_filename(f['filename'])[1]),[]).append(f)
        return json.dumps(dict(info={'name':'torch'},releases=releases))
    def stage_it(self):
        d=n.plan494(self.req);return n.stage494(dict(self.req,id=d['id'],plan=d['plan']))
    def test_actual_elf_and_cache(self):
        r=self.stage_it();self.assertEqual(r['rows'][0]['state'],'archive-candidate');self.assertFalse(r['runtime_ready']);self.assertFalse(r['executed']);self.assertEqual(n.status494(self.req),r)
        a=next(iter(r['audits'].values()));self.assertTrue(a['binaries']['torch/native.so']['page16k_segments']);self.assertEqual(a['metadata']['requires_dist'],['native-helper>=1']);self.assertNotIn('torch',sys.modules)
        self.assertEqual(self.stage_it(),r)
    def test_tag_filter(self):
        for tag in ('cp314-cp314-android_27_arm64_v8a','cp314-cp314-android_26_x86_64','cp313-cp313-android_26_arm64_v8a','cp314-cp314-manylinux_2_28_aarch64','cp314-cp314t-android_26_arm64_v8a','cp314-cp314-ios_16_0_arm64_iphoneos'):
            self.assertIsNone(n.select494('torch','',json.loads(self.catalog(self.make(tag))),ANDROID),tag)
        self.assertIsNotNone(n.select494('torch','',json.loads(self.catalog(self.make('cp310-abi3-android_21_arm64_v8a'))),ANDROID))
    def test_spec_and_latest(self):
        files=[self.make(version=v) for v in ('2.5','3.0','3.1rc1')];raw=json.loads(self.catalog(*files));self.assertEqual(n.select494('torch','<3',raw,ANDROID)['version'],'2.5');self.assertEqual(n.select494('torch','',raw,ANDROID)['version'],'3.0')
    def test_ios_build_only(self):
        with patch.object(n,'target494',return_value=IOS):
            self.req['catalog']={'torch':self.catalog(self.make('cp315-cp315-ios_16_0_arm64_iphoneos'))};r=self.stage_it();self.assertEqual(r['rows'][0]['state'],'signed-build-required');self.assertEqual(r['audits'],{});self.assertFalse(r['runtime_ready'])
    def test_ios_tag_filters(self):
        for tag in ('cp315-cp315-ios_17_0_arm64_iphoneos','cp315-cp315-ios_16_0_arm64_iphonesimulator','cp314-cp314-ios_16_0_arm64_iphoneos'):
            self.assertIsNone(n.select494('torch','',json.loads(self.catalog(self.make(tag))),IOS))
    def test_wrong_machine(self):
        bad=bytearray(self.elf);struct.pack_into('<H',bad,18,62);self.req['catalog']={'torch':self.catalog(self.make(binary=bad))}
        with self.assertRaisesRegex(ValueError,'ARM64'):self.stage_it()
    def test_corrupt_hash(self):
        w=self.make();self.req['catalog']={'torch':self.catalog(w)};(self.stage/w['filename']).write_bytes(b'bad')
        with self.assertRaisesRegex(ValueError,'hash/size'):self.stage_it()
    def test_archive_paths_and_unexpected_binary(self):
        for extra in ((('../bad',b'bad'),),(('torch/renamed.bin',self.elf),),(('torch/start.pth',b'bad'),)):
            self.req['catalog']={'torch':self.catalog(self.make(extra=extra))}
            with self.assertRaises(ValueError):self.stage_it()
    def test_wrong_metadata(self):
        self.req['catalog']={'torch':self.catalog(self.make(metadata_name='wrong'))}
        with self.assertRaisesRegex(ValueError,'identity'):self.stage_it()
    def test_old_pointer_kept(self):
        old=self.stage_it();self.req['catalog']={'torch':self.catalog(self.make(binary=b'bad',version='2.6'))}
        with self.assertRaises(ValueError):self.stage_it()
        self.assertEqual(n.status494(self.req),old)
    def test_tampered_cache(self):
        r=self.stage_it();dest=self.fixture.candidate/'mobile-native494'/r['id']/'archives';next(dest.iterdir()).write_bytes(b'bad')
        with self.assertRaisesRegex(ValueError,'hash/size'):n.status494(self.req)
    def test_no_wheel_and_metadata_request(self):
        self.req['catalog']={};self.assertEqual(n.plan494(self.req),dict(state='metadata',name='torch'));self.req['catalog']={'torch':self.catalog()};r=self.stage_it();self.assertEqual(r['rows'][0]['state'],'no-compatible-wheel');self.assertEqual(r['audits'],{})
    def test_concatenated_dispatch(self):
        code='\n'.join((ASSETS/x).read_text() for x in ('comfy_source480.py','comfy_frontend481.py','comfy_mobile492.py','comfy_mobile493.py','comfy_native494.py'));self.assertLess(len(code.encode()),100000);ns={};exec(code,ns);r=json.loads(ns['dispatch'](json.dumps(dict(op='mobile_metadata493',name='leaf',raw=json.dumps(dict(info={'name':'leaf'},releases={}))))));self.assertTrue(r['ok'],r)

if __name__=='__main__':unittest.main(verbosity=2)
