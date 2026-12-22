"""SDK-independent targeted regression guard; not a Dart parser/analyzer.
Reject void helpers with parameters under reserved zero-argument State hooks.
The actual Flutter analyzer is authoritative for all other overrides and types.
"""
import re, sys, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
HOOKS=('activate','deactivate','initState','dispose','didChangeDependencies','reassemble')
DECL=re.compile(r'\bvoid\s+('+'|'.join(HOOKS)+r')\s*\(([^)]*)\)\s*(?:async\s*)?(?:\{|=>)')
def violations(source):
    return [(source.count('\n',0,m.start())+1,m.group(1)) for m in DECL.finditer(source) if m.group(2).strip()]
def scan(root):
    return [f'{p.relative_to(root)}:{line}: reserved State hook {name} has parameters' for p in sorted(root.rglob('*.dart')) for line,name in violations(p.read_text(encoding='utf8'))]
class GuardTests(unittest.TestCase):
    def test_original_failure(self):
        self.assertEqual(violations('class Bad extends State<X> { void activate(String name){} }'),[(1,'activate')])
    def test_real_hooks_and_model_method(self):
        self.assertEqual(violations('@override void activate(){super.activate();} DockNode activate(String n)=>this; void _activateDockTab(String n){}'),[])
    def test_other_hooks(self):
        for name in HOOKS:self.assertEqual(violations(f'void {name}(int x) {{}}'),[(1,name)])
if __name__=='__main__':
    result=unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(GuardTests))
    errors=scan(ROOT/'Flutter/lib')
    for e in errors:print('[STOP]',e)
    if errors or not result.wasSuccessful():sys.exit(1)
    print('[PASS] reserved State lifecycle helper guard (static, not Dart compilation)')
