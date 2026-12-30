from pathlib import Path
import importlib.util,os,sys,subprocess,tempfile,unittest
from types import SimpleNamespace
from unittest.mock import patch
here=Path(__file__).resolve().parent
p=here/'build_adapter.py' if (here/'build_adapter.py').is_file() else here.parent/'Adapters/Android/build_adapter.py'
tools=Path.home()/'AppData/Local/Temp/avs-1003-android-rust-cache-01/Tools' if (here/'build_adapter.py').is_file() else here.parent/'Tools'
sys.path.insert(0,str(tools))
import build_speed as speed
spec=importlib.util.spec_from_file_location('adapter_fixture',p);a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
class CrossRust(unittest.TestCase):
 def test_same_inputs_reuse_and_ndk_change_isolated(self):
  with tempfile.TemporaryDirectory() as raw:
   p=Path(raw).resolve();root=p/'cache';root.mkdir()
   ndk=p/'source.properties';ndk.write_text('Pkg.Revision = 28')
   clang=p/'clang.exe';clang.write_bytes(b'compiler')
   (p/'Cargo.lock').write_text('lock')
   runs=[]
   ctx=SimpleNamespace(source=p,core=p,cargo='cargo',android_clang=clang,executable=lambda _: 'rustc',run=lambda *args,**kw:runs.append((args,os.environ.get('CARGO_TARGET_DIR'))))
   with patch.object(speed,'build_cache_root',return_value=root),patch.object(speed,'rust_identity',return_value=('key','x86_64-pc-windows-msvc')),patch.object(subprocess,'check_output',return_value='cargo-ndk 1'),patch.dict(os.environ,{'ANDROID_NDK_HOME':str(p),'CARGO_TARGET_DIR':'prior'}):
    a.cross_rust_build(ctx,p/'fresh1')
    a.cross_rust_build(ctx,p/'fresh2')
    ndk.write_text('Pkg.Revision = 29')
    a.cross_rust_build(ctx,p/'fresh3')
    self.assertEqual(os.environ['CARGO_TARGET_DIR'],'prior')
   self.assertEqual(runs[0][1],runs[1][1])
   self.assertNotEqual(runs[0][1],runs[2][1])
   self.assertNotEqual(runs[0][0],runs[1][0])
 def test_no_retry_on_actual_compiler_failure(self):
  def compile(*args,**kwargs):
   calls.append(1)
   raise subprocess.CalledProcessError(5,args)
  calls=[];ctx=SimpleNamespace(source=Path('.'),core=Path('.'),cargo='cargo',run=compile)
  with patch.object(speed,'build_cache_root',return_value=None):
   with self.assertRaises(subprocess.CalledProcessError):a.cross_rust_build(ctx,Path('avs-nonexistent-test-output'))
  self.assertEqual(calls,[1])
if __name__=='__main__':unittest.main(verbosity=2)
