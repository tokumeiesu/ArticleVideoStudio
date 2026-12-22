"""Independent graph/pose reference checks, not Dart execution."""
import random, math, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def layers(graph):
    pending=set(graph); done=set(); result=[]
    while pending:
        ready=sorted(v for v in pending if graph[v] <= done)
        if not ready: break
        result.append(ready);done.update(ready);pending.difference_update(ready)
    return result,pending
class Test(unittest.TestCase):
    def test_diamond_cycle_missing(self):
        self.assertEqual(layers({3:{1,2},2:{0},1:{0},0:set(),4:{4},5:{4},6:{99}}),([[0],[1,2],[3]],{4,5,6}))
        self.assertEqual(layers({0:{1},1:{0},2:{0},3:set()}),([[3]],{0,1,2}))
    def test_random_graphs_against_independent_reachability(self):
        rng=random.Random(639)
        for _ in range(1000):
            n=rng.randint(1,32);g={i:{j for j in range(n+1) if rng.random()<.07} for i in range(n)}
            cache={}; visiting=set()
            def depth(v):
                if v not in g or v in visiting:return None
                if v in cache:return cache[v]
                visiting.add(v);ds=[depth(k) for k in g[v]];visiting.remove(v)
                cache[v]=None if None in ds else 1+max(ds,default=-1)
                return cache[v]
            levels,blocked=layers(g)
            expected={v:depth(v) for v in g}
            self.assertEqual(blocked,{v for v,d in expected.items() if d is None})
            self.assertEqual({v:i for i,l in enumerate(levels) for v in l},{v:d for v,d in expected.items() if d is not None})
    def test_runtime_failure_propagation(self):
        g={0:set(),1:{0},2:{1},3:set(),4:{3}};seq,_=layers(g);out={}
        for l in seq:
            for v in l:
                if v!=0 and g[v]<=out.keys():out[v]=v
        self.assertEqual(out,{3:3,4:4})
    def test_pose_direction(self):
        # World down, inverse local rotation -> angle_length normalized output.
        def output(rot):return (math.atan2(-math.sin(rot),math.cos(rot))/math.pi+1)/2
        a=output(math.pi/2);b=output((a*2-1)*math.pi)
        self.assertAlmostEqual(a,.25);self.assertAlmostEqual(b,.75)
    def test_source_contract(self):
        p=(ROOT/'Flutter/lib/puppet_physics639.dart').read_text();d=(ROOT/'Flutter/lib/puppet_docks.dart').read_text()
        for token in ['counts[d.target]!=1','d.anchorIds.contains(b[\'node\'])','PuppetPhysicsSchedule639(graph)','_dependencies[id]!.every(next.containsKey)','for(final layer in schedule.layers)','PuppetPose606.evaluate(doc,values)','pose.unsupported>0','outputs=next']:
            self.assertIn(token,p)
        self.assertIn('session=PuppetPhysicsSession639(widget.doc)',d)
        self.assertNotIn('editRoot(',p);self.assertNotIn('.changed(',p)
if __name__=='__main__':unittest.main(verbosity=2)
