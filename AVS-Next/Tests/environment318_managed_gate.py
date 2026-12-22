"""Host-only compile orchestration tests. PE/CLI header fixtures are not compiled assemblies."""
import json, os, pathlib, struct, sys, tempfile, unittest, subprocess, xml.etree.ElementTree as ET
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'Tools'))
import openutau_aot317 as a
import mobile_openutau311 as prior
import android_openutau313 as android
import ios_openutau312 as ios

class Gate(unittest.TestCase):
    def setUp(self):
        td=tempfile.TemporaryDirectory();self.addCleanup(td.cleanup);self.root=pathlib.Path(td.name)
        self.host=self.root/'host';self.host.mkdir();self.project=self.host/'AvsOpenUtau.csproj'
        self.project.write_text(a.source_project(self.root/'source',self.root/'missing-native','android'))
        (self.host/'Exports.cs').write_text('fixture source only')
        self.log=self.root/'managed.log'
    def fixture(self,kind='valid'):
        # Deliberately minimal PE headers, to test output admission only.
        f=self.root/'fixture-dotnet';f.write_text('''#!'''+sys.executable+'''
import sys, pathlib, struct
args=sys.argv[1:];p=pathlib.Path(args[1]);out=pathlib.Path(args[args.index('-o')+1]);print('fixture process; not a compiler')
assert p.parent.name=='managed318-check'
assert 'NativeLibrary' not in p.read_text() and 'DirectPInvoke' not in p.read_text()
assert (p.parent/'Exports.cs').read_text()=='fixture source only'
assert '-p:EnableAotAnalyzer=true' in args
kind='''+repr(kind)+'''
if kind=='fail': print('CS0000 fixture compile failure');sys.exit(1)
for n in ('OpenUtau.Core','OpenUtau.Plugin.Builtin','libavs_openutau'):
    if kind=='missing' and n=='libavs_openutau':continue
    b=bytearray(512);b[:2]=b'MZ';struct.pack_into('<I',b,60,64);b[64:68]=b'PE\\0\\0';struct.pack_into('<H',b,84,224);struct.pack_into('<H',b,88,0x10b);struct.pack_into('<II',b,88+96+14*8,4096,72 if kind!='invalid' else 0)
    (out/(n+'.dll')).write_bytes(b)
''');f.chmod(0o755);return str(f)
    def test_entry_compile_checks_three_outputs(self):
        r=a.compile_entry(self.fixture(),self.project,self.log,dict(os.environ));self.assertEqual(set(r),{'OpenUtau.Core.dll','OpenUtau.Plugin.Builtin.dll','libavs_openutau.dll'});self.assertIn('NativeLibrary',self.project.read_text());self.assertIn('fixture process',self.log.read_text())
    def test_missing_entry_is_failure(self):
        with self.assertRaises((ValueError,OSError)):a.compile_entry(self.fixture('missing'),self.project,self.log,dict(os.environ))
    def test_bad_cli_header_is_failure(self):
        with self.assertRaisesRegex(ValueError,'CLI directory'):a.compile_entry(self.fixture('invalid'),self.project,self.log,dict(os.environ))
    def test_compiler_failure_preserves_log(self):
        with self.assertRaisesRegex(RuntimeError,'fixture compile failure'):a.compile_entry(self.fixture('fail'),self.project,self.log,dict(os.environ))
        self.assertIn('CS0000',self.log.read_text())
    def test_no_sdk_records_failure(self):
        dest=self.root/'diag'
        with patch.object(a.shutil,'which',return_value=None),self.assertRaisesRegex(RuntimeError,'SDK missing'):a.managed_diagnostic('ios',dest)
        r=json.loads((dest/'managed-diagnostic.json').read_text());self.assertEqual(r['status'],'FAILED');self.assertFalse(r['nativeCompiled']);self.assertFalse(r['runtimeVerified'])
    def test_legacy_source_only_requires_defer(self):
        legacy=prior.load('ou318_test',prior.ANDROID/'Prepare-OpenUtauMobile-E10d2g.py')
        with self.assertRaisesRegex(ValueError,'deferred'):legacy.prepare(self.root/'source',None,managed_only=True)
    def test_android_compile_failure_never_builds_native(self):
        # Call actual orchestration, using stubs for SDK and source preparation.
        tool=self.root/'llvm-readelf';(self.root/'clang').touch()
        with patch.object(android.sys,'platform','linux'),patch.object(android.platform,'machine',return_value='x86_64'),patch.object(prior,'android_tools',return_value=(self.root,self.root,self.root,tool)),patch.object(android.shutil,'which',return_value='dotnet'),patch.object(android.subprocess,'check_output',return_value='10.0.100'),patch.object(a,'prepare_managed_source'),patch.object(a,'write_host_project',return_value=self.project),patch.object(a,'compile_entry',side_effect=RuntimeError('C# failed')),patch.object(prior,'load') as native:
            with self.assertRaisesRegex(RuntimeError,'C# failed'):android.prepare(self.root/'candidate')
            native.assert_not_called();self.assertFalse((self.root/'candidate').exists())
    def test_ios_compile_failure_never_builds_native(self):
        with patch.object(a,'write_host_project',return_value=self.project),patch.object(ios.shutil,'which',return_value='dotnet'),patch.object(a,'compile_entry',side_effect=RuntimeError('C# failed')),patch.object(prior,'load') as native:
            with self.assertRaisesRegex(RuntimeError,'C# failed'):ios.construct(self.root/'source',self.root/'stage',self.root/'work')
            native.assert_not_called()
    def test_legacy_renderer_unchanged(self):
        old=ROOT.parent/'Source/Adapters/Android/BuildSupport/MobileCoreE10d2g'
        if not old.is_dir():self.skipTest('Foundation source not mounted')
        for n in ('AvsCoreRenderR128.cs','AvsMobileCoreHostE10d2g.cs'):self.assertEqual((old/n).read_bytes(),(prior.ANDROID/'MobileCoreE10d2g'/n).read_bytes())
if __name__=='__main__':unittest.main(verbosity=2)
