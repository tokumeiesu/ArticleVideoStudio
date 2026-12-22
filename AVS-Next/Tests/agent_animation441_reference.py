"""Independent reference checks; source wiring, not Rust/Flutter execution."""
import random,unittest,collections
from pathlib import Path
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text(encoding='utf8')
class Reference(unittest.TestCase):
 def test_eases(self):
  rng=random.Random(441)
  funcs=[lambda t:t,lambda t:float(t>=1),lambda t:t*t,lambda t:1-(1-t)**2,lambda t:t*t*(3-2*t)]
  for _ in range(1000):
   a,b=rng.uniform(.05,16),rng.uniform(.05,16)
   for f in funcs:
    self.assertEqual(f(0),0);self.assertEqual(f(1),1)
    values=[a+(b-a)*f(i/20) for i in range(21)]
    self.assertAlmostEqual(values[0],a);self.assertAlmostEqual(values[-1],b)
    self.assertTrue(all(min(a,b)-1e-12<=v<=max(a,b)+1e-12 for v in values))
 def test_lru_budget(self):
  rng=random.Random(441);cache=collections.OrderedDict();total=0;limit=24000
  for i in range(2000):
   key=rng.randrange(100);size=rng.randrange(1,30000)
   if key in cache:total-=cache.pop(key)
   if size<=limit:
    while cache and (total+size>limit or len(cache)>=96):total-=cache.popitem(last=False)[1]
    cache[key]=size;total+=size
   self.assertEqual(sum(cache.values()),total);self.assertLessEqual(total,limit)
 def test_wiring(self):
  r=read('Core/avs_core/src/video_agent436.rs');p=read('Flutter/lib/video_agent435.dart');a=read('Flutter/lib/ai_production.dart');t=read('Flutter/lib/timeline_media430.dart');u=read('Flutter/lib/ai_docks.dart')
  for v in ['AgentStep436::Animate','Command::SetTransformChannel','Command::SetTransformEase','!n.transform_keys.iter().any','clip_media430::speed(n)==(1.,1.)','!animated.contains(&id)','"transform_keys":n.transform_keys','e.commit(stage.project)?']:self.assertIn(v,r)
  self.assertIn("case 'animate'",p);self.assertIn('keyed_channels',a);self.assertIn('_agentKeys441(after,rate)',u)
  for v in ['ready.get(key)','ready.put(key,compact)','sourceStamp(path)!=stamp','originalStat.size!=h.getUint64','maxBytes=24*1024*1024','Uint8List.fromList','_entries.remove(_entries.keys.first)']:self.assertIn(v,t)
if __name__=='__main__':unittest.main()
