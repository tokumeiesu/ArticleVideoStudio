"""Narrow source checks for repeated regressions. Real Flutter analysis is authoritative."""
import re,sys,unittest
from pathlib import Path
from flutter_lifecycle_guard import violations
ROOT=Path(__file__).resolve().parents[1]
# ? followed by .digit is tokenized as null-aware access, not conditional decimal.
# Exclude the second ? of ?? (null coalescing). Include interpolation in strings.
DECIMAL=re.compile(r'(?<!\?)\?\.\d')
# A pattern declaration must terminate before a separate variable declaration.
# Narrow to simple call initializers; not a complete Dart parser.
RECORD_CHAIN=re.compile(r'\b(?:final|var)\s+\(\s*\w+\s*,\s*\w+(?:\s*,\s*\w+)*\s*\)\s*=\s*\w+(?:\.\w+)*\([^()]*\)\s*,\s*\w+\s*=')
def scan(root):
    errors=[]
    for p in sorted(q for folder in ('Flutter/lib','Flutter/test','Adapters') for q in (root/folder).rglob('*.dart')):
        text=p.read_text(encoding='utf8')
        for m in DECIMAL.finditer(text):
            errors.append(f'{p.relative_to(root)}:{text.count(chr(10),0,m.start())+1}: ambiguous conditional decimal; use ? 0.x : ...')
        for m in RECORD_CHAIN.finditer(text):
            errors.append(f'{p.relative_to(root)}:{text.count(chr(10),0,m.start())+1}: record pattern cannot share declaration with another variable')
        if p.name=='puppet_docks.dart':
            depth=text.split('Future<void> bakeDepth622()',1)[1].split('if(!mounted||result==null)',1)[0]
            if re.search(r'\b(?:spatial|ik|ikError)\b',depth):
                errors.append(f'{p.relative_to(root)}: depth-key dialog references IK-only state')
        for line,name in violations(text):errors.append(f'{p.relative_to(root)}:{line}: reserved lifecycle hook {name} takes arguments')
    return errors
class TestSourceGate(unittest.TestCase):
    def test_decimal(self):
        for s in ('flag?.05:.14',"kind=='x'?.58:.9"):
            self.assertTrue(DECIMAL.search(s))
        for s in ('flag ? 0.05 : 0.14','x??.2','x?.value'):
            self.assertFalse(DECIMAL.search(s))
    def test_known_callback_and_lifecycle(self):
        d=(ROOT/'Flutter/lib/generation_docks.dart').read_text(encoding='utf8')
        self.assertIn("}}:null,icon:const Icon(Icons.download),label:const Text('公式テンプレートから不足モデルを確認')",d)
        d=(ROOT/'Flutter/lib/deck_dock560.dart').read_text(encoding='utf8')
        self.assertIn('void _activateDeck(DockServices s,String deck)',d)
        self.assertIn('_activateDeck(s,id)',d)
    def test_record_chain(self):
        for s in ('final (a,b)=chain(d,rig,end,poses),out=Map.of(poses);','var (nx,ny)=key.dimensions(doc),n=count();'):
            self.assertTrue(RECORD_CHAIN.search(s))
        for s in ('final (a,b)=chain(d,rig,end,poses);final out=Map.of(poses);','final x=foo(a,b),y=bar();','final (x,y)=(1,2);'):
            self.assertFalse(RECORD_CHAIN.search(s))
    def test_tree(self):self.assertEqual(scan(ROOT),[])
if __name__=='__main__':unittest.main(verbosity=2)
