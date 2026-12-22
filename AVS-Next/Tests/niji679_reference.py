"""Reference and source-wiring checks, not execution of Dart."""
import itertools, math, unittest, zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def event(items,keys):
    value=None
    for key,v in items:
        if not key and value is None:value=v
        if key and key in keys:return v
    return value
class Test(unittest.TestCase):
    def test_event_priority(self):
        items=[('',.25),('B',.8),('A',.6),('',.1)]
        for a,b in itertools.product([False,True],repeat=2):
            keys={k for k,on in [('A',a),('B',b)] if on}
            self.assertEqual(event(items,keys),.8 if b else .6 if a else .25)
        self.assertIsNone(event([('A',.6)],set()))
    def test_unmap_and_damping_reference(self):
        for i in range(101):
            v=i/100;lo,hi=-2,2
            self.assertAlmostEqual((lo+(hi-lo)*v-lo)/(hi-lo),v)
            d=v+(0-v)*.001**(.033*6)
            self.assertLessEqual(d,v);self.assertGreaterEqual(d,0)
    def test_upstream(self):
        with zipfile.ZipFile('/mnt/data/nijiexpose-main.zip') as z:
            p=z.read('nijiexpose-main/native/src/tracking/package.cpp').decode();e=z.read('nijiexpose-main/native/src/tracking/expr.cpp').decode()
        for token in ('"value_map"','item.id.empty() && !valSet','neIsEventOn(item.id[0])','result=unmapAxis(binding,outVal)','result=unmapAxis(binding_,outVal)'):self.assertIn(token,p)
        for token in ('"BLEND",1','"BONE_X",1','"time",0','"clamp",3','"lerp",3'):self.assertIn(token,e)
    def test_wiring_and_bounds(self):
        s=(ROOT/'Flutter/lib/niji_session607.dart').read_text();e=(ROOT/'Flutter/lib/niji_expression679.dart').read_text();live=(ROOT/'Flutter/lib/niji_live607.dart').read_text()
        for token in ("type=='EventBinding'","type=='ExpressionBinding'",'events.contains(id)','ax.value(_dampen','expressionSources','ratioKeys','continuousBindings'):self.assertIn(token,s)
        for token in ('source.length>1024','depth>32','++nodes>256','sourceFunctions','parser.pos!=source.length','y==0?null:x/y'):self.assertIn(token,e)
        for token in ('onPointerCancel','KeyUpEvent','source.clearEventKeys()','!session.continuousBindings','events:_eventKeys,time:now/1000000','source.session.ratioKeys'):self.assertIn(token,live)
if __name__=='__main__':unittest.main(verbosity=2)
