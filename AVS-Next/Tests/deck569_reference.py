"""Independent math and source wiring, not native GPU or compiler execution."""
import unittest,random
from pathlib import Path
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text(encoding='utf8')
class Deck569(unittest.TestCase):
 def test_fade_group_once(self):
  rng=random.Random(569)
  for _ in range(2000):
   old,new,foreground=[rng.random() for _ in range(3)];p=rng.random();a=rng.random()
   incoming=foreground*a+new*(1-a)
   self.assertAlmostEqual(old*(1-p)+incoming*p,old*(1-p)+foreground*a*p+new*(1-a)*p)
 def test_wipe_boundaries(self):
  for width,height in [(1,1),(3,5),(32,18),(127,73)]:
   for direction in range(3,7):
    counts=[]
    for q in [0,1,16384,32768,49152,65534,65535]:
     n=0
     for y in range(height):
      for x in range(width):
       u,v=(x+.5)/width,(y+.5)/height
       n+=([u,1-u,v,1-v][direction-3]<q/65535)
     counts.append(n)
    self.assertEqual(counts[0],0);self.assertEqual(counts[-1],width*height);self.assertEqual(counts,sorted(counts))
 def test_scope_and_gpu_wiring(self):
  c=read('Core/avs_core/src/deck_motion566.rs');p=read('Core/avs_core/src/preview.rs');g=read('Core/avs_core/src/gpu.rs');w=read('Core/avs_core/src/gpu_composite.wgsl');scope=read('Core/avs_core/src/photo_group.rs')
  for x in ['opaque569(p,s)','v.transform.opacity*=scope.opacity','v.group_scopes.push(scope.clone())','plan[first..first+count]']:self.assertIn(x,c)
  self.assertIn('v.group_scopes.extend(motion_scopes)',p);self.assertIn('(progress<<8)|direction',g);self.assertIn('p.blend_flags.w == 1u',w);self.assertIn('coordinate < progress',w);self.assertIn('q<=65535',scope)
 def test_caption_same_slide_and_duplication(self):
  c=read('Core/avs_core/src/deck560.rs');link=read('Core/avs_core/src/subtitle_link439.rs')
  for x in ['subtitle_link439::new_link(&id,&n','subtitle_link439::remap_slide569(&mut n,&remap,source.duration)']:self.assertIn(x,c)
  for x in ['source.parent==n.parent','!together','subtitles436::inverse','n.parent.as_deref(),n.lane.as_str()','link["owner"]=json!(n.id)']:self.assertIn(x,link)
 def test_ui_and_ai(self):
  ui=read('Flutter/lib/deck_dock560.dart');ai=read('Flutter/lib/deck_ai561.dart')
  for x in ['アニメーションウィンドウ','timelineTransformKeys(nodes)','s.transport.seek(at)','素材固有キーフレーム','crossfade','wipe_left','wipe_right','wipe_up','wipe_down']:self.assertIn(x,ui)
  for x in ['crossfade','wipe_left','wipe_right','wipe_up','wipe_down','deckMotionRequested568(instruction568)']:self.assertIn(x,ai)
if __name__=='__main__':unittest.main(verbosity=2)
