"""Independent reference checks, not Dart runtime execution."""
import unittest, random, math, copy
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def x_at(f,w,n):return 12+f/max(1,n-1)*max(1,w-24)
def frame_at(x,w,n):return min(n-1,max(0,math.floor((x-12)/max(1,w-24)*(n-1)+.5)))
def paste(keys, entries, frame, replace=False, axes=(0,1)):
    out=copy.deepcopy(keys)
    for axis,value,tension in entries:
        if axis not in axes or (axis,frame) in out and not replace:raise ValueError('collision or axis')
        out.setdefault((axis,frame),{}).update(value=value,tension=tension)
    return out
class Tests(unittest.TestCase):
    def test_coordinate_round_trip(self):
        rng=random.Random(644)
        for _ in range(2000):
            n=rng.randint(1,1000000);w=rng.uniform(240,12000);f=rng.randrange(n)
            self.assertEqual(frame_at(x_at(f,w,n),w,n),f)
            self.assertEqual(frame_at(-100,w,n),0);self.assertEqual(frame_at(w+100,w,n),n-1)
    def test_copy_two_axes(self):
        k={(0,0):{'value':.2,'tension':.4},(1,0):{'value':.5,'tension':.8},(1,5):{'value':.1,'unknown':True}};before=copy.deepcopy(k)
        entries=[(a,k[a,0]['value'],k[a,0]['tension']) for a in [0,1]]
        with self.assertRaises(ValueError):paste(k,entries,5)
        self.assertEqual(k,before);r=paste(k,entries,5,True);self.assertEqual(r[0,5],k[0,0]);self.assertTrue(r[1,5]['unknown']);self.assertEqual(k,before)
    def test_invalid_axis_atomic(self):
        k={};entries=[(0,0,.5),(1,1,.5)]
        with self.assertRaises(ValueError):paste(k,entries,5,axes=(0,))
        self.assertEqual(k,{})
    def test_wiring(self):
        lib=ROOT/'Flutter/lib';track=(lib/'puppet_anim_tracks644.dart').read_text();view=(lib/'puppet_anim_view643.dart').read_text();edit=(lib/'puppet_anim_edit643.dart').read_text()
        for token in ['ListView.builder','onHorizontalDragStart','onHorizontalDragUpdate','onHorizontalDragEnd','onHorizontalDragCancel','frames.contains(to)','ScrollController','frameAt','nearest']:self.assertIn(token,track)
        for token in ['PuppetAnimTracks644','PuppetAnimEdit643.move','copyFrame644','pasteFrame644','jump644','Navigator.pop(context,draft)']:self.assertIn(token,view)
        self.assertIn('next=setKey(next',edit);self.assertIn('replace:replace',edit)
if __name__=='__main__':unittest.main(verbosity=2)
