"""Actual approved wheel catalog and execution; GUI wiring is source-only."""
import tempfile, unittest, copy
from pathlib import Path
from comfy_custom_mixed450 import fixture,MODULE,desktop,g,node,read
CODE='''
class Source:
 FUNCTION='run'
 RETURN_TYPES=('INT','STRING','BOOLEAN')
 @classmethod
 def INPUT_TYPES(cls):return {'required':{'value':('INT',{'default':7})}}
 def run(self,value):return (value,'typed',True)
class Consumer:
 FUNCTION='run'
 RETURN_TYPES=('INT',)
 @classmethod
 def INPUT_TYPES(cls):return {'required':{'value':('FLOAT',{'default':1.0}),'enabled':('BOOLEAN',{'default':False})},'optional':{'factor':('INT',{'default':2})}}
 def run(self,value,enabled,factor=3):return (int(value)*factor if enabled else 1,)
NODE_CLASS_MAPPINGS={'Source467':Source,'Consumer467':Consumer}
'''
class Typed(unittest.TestCase):
 def test_catalog_and_runtime(self):
  with tempfile.TemporaryDirectory() as tmp:
   root=Path(tmp);lock=fixture(root,CODE);entries=desktop.lock_entries(lock)
   cat=desktop.execution(dict(op='import_check',module=MODULE,lock=lock,approved=True,catalog466=True),root)['catalog466'];self.assertEqual(cat['skipped'],0)
   self.assertEqual(cat['nodes'][0]['outputs'],['INT','STRING','BOOLEAN']);self.assertEqual(cat['nodes'][1]['inputs'][2],dict(name='factor',kind='INT',required=False,default=2))
   graph={'a':node('Source467',value=7),'b':node('Consumer467',value=['a',0],enabled=['a',2]),'c':node('EmptyImage',width=['b',0],height=1,batch_size=1,color=0x123456),'s':node('SaveImage',images=['c',0],filename_prefix=['a',1])}
   q=dict(op='custom_execute',approved=True,module=MODULE,workflow=graph)
   for factor,width in [(None,21),(2,14)]:
    if factor is not None:graph['b']['inputs']['factor']=factor
    out=g.execute_custom(q,root,entries)['outputs'][0];self.assertEqual(out['label'],'typed');self.assertEqual(read(out),((width,1),bytes([0x12,0x34,0x56])*width))
   for port in (1,2,3):
    bad=copy.deepcopy(q);bad['workflow']['b']['inputs']['value']=['a',port]
    with self.assertRaises(ValueError):g.execute_custom(bad,root,entries)
 def test_source_connections(self):
  root=Path(__file__).resolve().parents[1]/'Flutter/lib';canvas=(root/'workflow_canvas435.dart').read_text();dock=(root/'generation_docks.dart').read_text()
  for token in ['parseCatalog467','compatible467','disconnect467','graphOutputs450(g,k,widget.catalog)','socketOptions435(latest,id,input,widget.catalog)','_Wires435(g,Map.of(positions),c.primary,widget.catalog)','inputs.remove(entry.key)']:self.assertIn(token,canvas)
  for token in ['catalog:currentCatalog467','customModule.addListener(moduleChanged467)','clearCatalog467();numpyTensor','clearCatalog467();torchTensor','checkGraph435(graph,parsedCatalog467)']:self.assertIn(token,dock)
if __name__=='__main__':unittest.main()
