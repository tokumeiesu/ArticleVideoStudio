"""Independent key-edit reference plus Dart wiring checks (not Dart execution)."""
import copy,random,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def edit(keys,op,frame,to=None,value=None,replace=False):
    result=copy.deepcopy(keys)
    if op=='move':
        if to==frame:return result
        if to in result:raise ValueError('collision')
        result[to]=result.pop(frame)
    elif op=='set':
        if frame in result and not replace:raise ValueError('collision')
        result.setdefault(frame,{})['value']=value
    elif op=='delete':del result[frame]
    return dict(sorted(result.items()))
class Tests(unittest.TestCase):
    def test_order_metadata(self):
        rng=random.Random(643)
        for _ in range(1000):
            frames=rng.sample(range(100),10);keys={f:{'value':rng.random(),'unknown':f} for f in frames};before=copy.deepcopy(keys);src=frames[0];dest=next(i for i in range(100) if i not in keys)
            out=edit(keys,'move',src,dest);self.assertEqual(out[dest],keys[src]);self.assertEqual(list(out),sorted(out));self.assertEqual(keys,before)
    def test_collision(self):
        k={0:{'value':0,'unknown':1},10:{'value':1}};before=copy.deepcopy(k)
        with self.assertRaises(ValueError):edit(k,'move',0,10)
        with self.assertRaises(ValueError):edit(k,'set',0,value=.5)
        self.assertEqual(edit(k,'set',0,value=.5,replace=True)[0],{'value':.5,'unknown':1});self.assertEqual(k,before)
    def test_remove(self):
        self.assertEqual(edit({0:{'value':0}},'delete',0),{})
    def test_wiring(self):
        lib=ROOT/'Flutter/lib';src=(lib/'puppet_anim_edit643.dart').read_text();view=(lib/'puppet_anim_view643.dart').read_text();dock=(lib/'puppet_docks.dart').read_text()
        for token in ['PuppetAnimation642.read(doc,name)','read(next,name)','doc.editRoot','merge_mode',"'Forced'",'ks.sort','ks.isEmpty','if(!replace)','移動先にキーがあります']:self.assertIn(token,src)
        for token in ['PuppetAnimEdit643.create','PuppetAnimEdit643.move','PuppetAnimEdit643.remove','PuppetAnimEdit643.interpolation','PuppetTextureCanvas','Navigator.pop(context,draft)']:self.assertIn(token,view)
        self.assertIn('PuppetAnimView643(doc:doc)',dock);self.assertIn('await save(current,model,folder,next)',dock)
if __name__=='__main__':unittest.main(verbosity=2)
