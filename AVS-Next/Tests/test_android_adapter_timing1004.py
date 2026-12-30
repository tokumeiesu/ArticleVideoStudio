from pathlib import Path
from types import SimpleNamespace
import ast,contextlib,io,subprocess,unittest
p=Path(__file__).with_name('build_adapter.py')
if not p.is_file():p=Path(__file__).resolve().parents[1]/'Adapters/Android/build_adapter.py'
name={'ensure_rust_targets','_timed_prepare'}
tree=ast.parse(p.read_text(encoding='utf8'))
mod=ast.Module(body=[n for n in tree.body if (isinstance(n,ast.FunctionDef) and n.name in name) or (isinstance(n,ast.Assign) and any(isinstance(x,ast.Name) and x.id=='ANDROID_RUST_TARGETS' for x in n.targets))],type_ignores=[])
ns={};exec(compile(mod,str(p),'exec'),ns)
class Prepare(unittest.TestCase):
 def setUp(self):
  self.calls=[];self.ctx=SimpleNamespace(rustup='rustup',core=Path('.'),run=lambda *args,**kw:self.calls.append(args))
 def test_warm_no_install(self):
  ns['ensure_rust_targets'](self.ctx,lambda *a,**k:'aarch64-linux-android\nx86_64-linux-android\n')
  self.assertEqual(self.calls,[])
 def test_missing_only(self):
  ns['ensure_rust_targets'](self.ctx,lambda *a,**k:'aarch64-linux-android\n')
  self.assertEqual(self.calls,[('rustup','target','add','x86_64-linux-android')])
 def test_probe_failure_uses_standard_install(self):
  def bad(*a,**kw):raise subprocess.CalledProcessError(1,['rustup'])
  ns['ensure_rust_targets'](self.ctx,bad)
  self.assertEqual(self.calls,[('rustup','target','add','aarch64-linux-android','x86_64-linux-android')])
 def test_timing_keeps_result_and_failure(self):
  def bad():raise ValueError('unchanged')
  b=io.StringIO()
  with contextlib.redirect_stdout(b):
   self.assertIs(ns['_timed_prepare']('fast',lambda:True),True)
   with self.assertRaisesRegex(ValueError,'unchanged'):ns['_timed_prepare']('error',bad)
  self.assertRegex(b.getvalue(),r'Android adapter/fast: .* \(PASS\)')
  self.assertRegex(b.getvalue(),r'Android adapter/error: .* \(STOP\)')
if __name__=='__main__':unittest.main(verbosity=2)
