"""Independent timing/collision math plus wiring checks; not Rust/Dart execution."""
import unittest,random,pathlib
R=pathlib.Path(__file__).resolve().parents[1]
def interval(source,begin,end):
    start,duration,offset,a,b=source
    def invert(t):
        lo,hi=0.,float(duration)
        target=max(0,min(t-offset,duration*(a+b)/2))
        for _ in range(48):
            mid=(lo+hi)/2
            if mid*(a+(b-a)*mid/(2*duration))<target:lo=mid
            else:hi=mid
        return start+round((lo+hi)/2)
    u,v=invert(begin),invert(end)
    return (u,v) if v>u else None

def blocked(spans):
    all_end=changed_end=-1
    for a,b,c in sorted(spans):
        if (c and all_end>a) or changed_end>a:return True
        all_end=max(all_end,b)
        if c:changed_end=max(changed_end,b)
    return False
class Follow(unittest.TestCase):
    def test_move_trim_speed(self):
        self.assertEqual(interval((1000,10000,0,1,1),2000,4000),(3000,5000))
        self.assertEqual(interval((1000,5000,0,2,2),2000,4000),(2000,3000))
        self.assertIsNone(interval((4000,2000,6000,2,2),2000,4000))
        self.assertEqual(interval((2500,2500,3000,2,2),2000,4000),(2500,3000))
        rng=random.Random(439)
        for _ in range(2000):
            d=rng.randrange(1000,1000000);a,b=[rng.uniform(.125,8) for _ in range(2)];u,v=sorted(rng.sample(range(d+1),2));offset=rng.randrange(10000);start=rng.randrange(10000)
            f=lambda t:offset+t*(a+(b-a)*t/(2*d))
            self.assertEqual(interval((start,d,offset,a,b),f(u),f(v)),(start+u,start+v))
    def test_collision_sweep(self):
        rng=random.Random(440)
        for _ in range(1000):
            rows=[(x:=rng.randrange(0,100),x+rng.randrange(1,30),rng.choice([True,False])) for _ in range(rng.randrange(1,15))]
            expected=any((c or f) and a<e and d<b for i,(a,b,c) in enumerate(rows) for d,e,f in rows[i+1:])
            self.assertEqual(blocked(rows),expected)
        self.assertFalse(blocked([(0,5,True),(5,10,False)]))
    def test_wiring(self):
        read=lambda n:(R/n).read_text(encoding='utf-8')
        core=read('Core/avs_core/src/lib.rs');link=read('Core/avs_core/src/subtitle_link439.rs');subs=read('Core/avs_core/src/subtitles436.rs');agent=read('Core/avs_core/src/video_agent436.rs');parser=read('Flutter/lib/video_agent435.dart')
        self.assertIn('subtitle_link439::refresh(&mut p)',core)
        for x in ['link["last"]!=current&&!together','link["owner"]','blocked.contains(&(n.parent.clone(),n.lane.clone()))','n.visible=u.visible','source_unavailable']:self.assertIn(x,link)
        self.assertIn('new_link(&placement,&source,&lane,&cue)',subs)
        for x in ['AgentStep436::Move','AgentStep436::Transform','overwrite:false','n.transform_keys.is_empty()','agent move would overlap']:self.assertIn(x,agent)
        self.assertIn("case 'move'",parser);self.assertIn("case 'transform'",parser)
if __name__=='__main__':unittest.main()
