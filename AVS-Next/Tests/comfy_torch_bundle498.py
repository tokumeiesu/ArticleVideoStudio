"""Actual ARM64 ELF packaging and signed-asset probe contracts; no PyTorch mobile runtime."""
import hashlib,json,os,shutil,subprocess,sys,tempfile,unittest,zipfile
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/embedded_python'
sys.path[:0]=[str(ROOT/'Adapters/Android'),str(ASSETS),str(ASSETS/'Packaging-E11c-25.0.zip')]
import torch_bundle498 as b
import comfy_probe496 as p
import python_build263 as build

class BundleTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        t=tempfile.TemporaryDirectory();cls.addClassCleanup(t.cleanup);root=Path(t.name)
        c=root/'fixture.c';c.write_text('int avs_test498(void){return 498;}');out=root/'fixture.so'
        subprocess.run(['clang','--target=aarch64-linux-android26','-fuse-ld=lld','-nostdlib','-shared','-fPIC','-Wl,-z,max-page-size=16384',str(c),'-o',str(out)],check=True,capture_output=True)
        cls.elf=out.read_bytes()
    def setUp(self):
        t=tempfile.TemporaryDirectory();self.addCleanup(t.cleanup);self.root=Path(t.name);self.archive=self.root/'avs-python-e10a.zip'
        with zipfile.ZipFile(self.archive,'w') as z:z.writestr('lib/python3.14/encodings/__init__.py','pass');z.writestr('lib/python3.14/avs_worker_e10a.py','pass')
    def make(self,name='torch',version='2.5',tag='cp314-cp314-android_26_arm64_v8a',deps=(),requires='>=3',missing=False,extra=()):
        mod=name.replace('-','_');dist=mod+'-'+version+'.dist-info/';fn=self.root/(mod+'-'+version+'-'+tag+'.whl');native='android' in tag
        with zipfile.ZipFile(fn,'w') as z:
            z.writestr(mod+'/__init__.py','raise RuntimeError("must never execute during staging")')
            if native:
                z.writestr(mod+'/_C.cpython-314-aarch64-linux-android.so',self.elf)
                if not missing:
                    z.writestr(mod+'/lib/libtorch_cpu.so',self.elf);z.writestr(mod+'/lib/libtorch_python.so',self.elf)
            z.writestr(dist+'METADATA',f'Name: {name}\nVersion: {version}\nRequires-Python: {requires}\n'+''.join('Requires-Dist: '+d+'\n' for d in deps))
            z.writestr(dist+'WHEEL',f'Wheel-Version: 1.0\nRoot-Is-Purelib: {str(not native).lower()}\nTag: {tag}\n')
            for n,v in extra:z.writestr(n,v)
        return fn
    def lock(self):
        lock=self.root/'lock498.json';lock.write_text(json.dumps(b.create_lock(self.root,ASSETS)));return lock
    def test_real_elf_stage_and_receipt(self):
        self.make(deps=['helper>=1; sys_platform == "android"']);self.make('helper','1.0','py3-none-any');r=b.stage(self.lock(),self.archive,ASSETS)
        self.assertFalse(r['runtime_ready']);self.assertEqual(len(r['wheels']),2)
        with zipfile.ZipFile(self.archive) as z:
            self.assertEqual(z.read(b.PREFIX+'site/torch/lib/libtorch_cpu.so'),self.elf)
            self.assertEqual(json.loads(z.read(b.PREFIX+'receipt.json')),r);self.assertIsNone(z.testzip())
            self.assertEqual(z.read('lib/python3.14/encodings/__init__.py'),b'pass')
        self.assertNotIn('torch',sys.modules)
    def test_wrong_platform(self):
        self.make(tag='cp314-cp314-manylinux_2_28_aarch64')
        with self.assertRaisesRegex(ValueError,'not Android'):self.lock()
    def test_no_python_binding(self):
        self.make(missing=True);original=self.archive.read_bytes()
        with self.assertRaisesRegex(ValueError,'full Python torch'):b.stage(self.lock(),self.archive,ASSETS)
        self.assertEqual(self.archive.read_bytes(),original)
    def test_dependency_missing(self):
        self.make(deps=['helper>=1; sys_platform == "android"']);original=self.archive.read_bytes()
        with self.assertRaisesRegex(ValueError,'unresolved wheelhouse'):b.stage(self.lock(),self.archive,ASSETS)
        self.assertEqual(self.archive.read_bytes(),original)
    def test_dependency_python_mismatch(self):
        self.make(deps=['helper>=1']);self.make('helper','1.0','py3-none-any',requires='<3.14')
        with self.assertRaisesRegex(ValueError,'Python version mismatch'):b.stage(self.lock(),self.archive,ASSETS)
    def test_hash_changed(self):
        fn=self.make();lock=self.lock();fn.write_bytes(b'tampered')
        with self.assertRaisesRegex(ValueError,'hash/identity'):b.stage(lock,self.archive,ASSETS)
    def test_no_opt_in(self):
        with patch.dict(os.environ,{b.LOCK_ENV:''}):self.assertIsNone(b.prepare(None,self.archive))
    def test_probe_requires_device_and_dedicated_process(self):
        with self.assertRaisesRegex(ValueError,'dedicated'):p.bundled_torch498({'disposable_process':True})
        with patch.object(p.sys,'platform','android'),patch.object(p.sys,'prefix',str(self.root)):
            with self.assertRaisesRegex(ValueError,'dedicated'):p.bundled_torch498({})
            with self.assertRaisesRegex(ValueError,'does not contain'):p.bundled_torch498({'disposable_process':True})
    def test_probe_uses_verified_site_only(self):
        self.make();r=b.stage(self.lock(),self.archive,ASSETS)
        with zipfile.ZipFile(self.archive) as z:z.extractall(self.root/'home')
        with patch.object(p.sys,'platform','android'),patch.object(p.sys,'prefix',str(self.root/'home')),patch.object(p,'imports496',return_value={'tensor497':{'cpu_ok':False}}) as probe:
            out=p.bundled_torch498({'disposable_process':True});self.assertEqual(out['id'],r['id']);self.assertFalse(out['runtime_ready']);probe.assert_called_once_with(['torch'],[self.root/'home'/b.PREFIX/'site'],check_tensor=True)
            (self.root/'home'/b.PREFIX/'site/torch/__init__.py').write_text('tamper')
            with self.assertRaisesRegex(ValueError,'integrity'):p.bundled_torch498({'disposable_process':True})
    def test_build_paths_wired(self):
        self.assertIn('torch_acquire499.prepare(ctx,out/ASSET)',(ROOT/'Adapters/Android/python_build263.py').read_text())
        self.assertIn('avs_torch498/receipt.json',(ROOT/'Adapters/Android/AvsPythonAssets263.kt').read_text())
        self.assertIn('mobile_bundled_torch498',(ROOT/'Flutter/lib/embedded_ai_runtime.dart').read_text())
        self.assertIn('probeApkTorch498(context)',(ROOT/'Flutter/lib/comfy_upstream_service479.dart').read_text())
        code='\n'.join((ASSETS/n).read_text() for n in ('comfy_source480.py','comfy_frontend481.py','comfy_mobile492.py','comfy_mobile493.py','comfy_native494.py','comfy_native495.py','comfy_probe496.py'));self.assertLess(len(code.encode()),100000);ns={};exec(code,ns);self.assertFalse(json.loads(ns['dispatch'](json.dumps({'op':'mobile_bundled_torch498','disposable_process':True})))['ok'])

if __name__=='__main__':unittest.main(verbosity=2)
