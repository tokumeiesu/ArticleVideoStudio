import json,sys,tempfile,unittest
from pathlib import Path
from comfy_custom_mixed450 import fixture,MODULE,desktop,CODE

class Catalog(unittest.TestCase):
 def test_approved_catalog(self):
    code=CODE+'''
class Scalar:
 FUNCTION='run'
 RETURN_TYPES=('INT','STRING')
 @classmethod
 def INPUT_TYPES(cls):return {'required':{'count':('INT',{'default':7})},'optional':{'name':('STRING',{'default':'abc'})}}
 def __init__(self):raise RuntimeError('must not instantiate')
class Hidden(Scalar):
 @classmethod
 def INPUT_TYPES(cls):return {'hidden':{'x':('STRING',)}}
class Enum(Scalar):
 @classmethod
 def INPUT_TYPES(cls):return {'required':{'x':(['a','b'],)}}
NODE_CLASS_MAPPINGS.update({'Scalar466':Scalar,'Hidden466':Hidden,'Enum466':Enum})
'''
    with tempfile.TemporaryDirectory() as tmp:
     root=Path(tmp);lock=fixture(root,code);q={'module':MODULE,'catalog466':True}
     plan=desktop.execution(dict(q,op='import_plan'),root);self.assertFalse(plan['executed']);self.assertNotIn(MODULE,sys.modules)
     with self.assertRaises(ValueError):desktop.execution(dict(q,op='import_check',lock=lock),root)
     out=desktop.execution(dict(q,op='import_check',lock=lock,approved=True),root)['catalog466'];self.assertEqual(out['skipped'],3);self.assertEqual(out['nodes'][0]['inputs'][0]['default'],7);self.assertEqual(out['nodes'][1]['inputs'][0]['choices473'],['a','b'])
     self.assertNotIn(MODULE,sys.modules)
     tensor=desktop.import_snapshot(dict(q,op='import_check',tensor_catalog466=True),root,desktop.lock_entries(lock),lock)['catalog466'];self.assertEqual(tensor['skipped'],1);self.assertEqual(len(tensor['nodes']),4)
 def test_tampered(self):
    with tempfile.TemporaryDirectory() as tmp:
     root=Path(tmp);lock=fixture(root);(root/(lock['packages'][0]['sha256']+'.whl')).write_bytes(b'bad')
     with self.assertRaises(ValueError):desktop.execution(dict(op='import_check',module=MODULE,catalog466=True,approved=True,lock=lock),root)
if __name__=='__main__':unittest.main()
