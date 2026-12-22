"""Independent route geometry and source wiring checks, not Rust execution."""
from pathlib import Path
import unittest,random,math
R=Path(__file__).resolve().parents[1]
def read(p):return (R/p).read_text()
def crosses(a,b,r):
    axis=1 if a[0]==b[0] else 0; other=1-axis
    return r[other]<a[other]<r[other+2] and max(a[axis],b[axis])>r[axis] and min(a[axis],b[axis])<r[axis+2]
class Deck578(unittest.TestCase):
    def test_reference_detour(self):
        rng=random.Random(578)
        for _ in range(2500):
            x=rng.uniform(-.4,.4);y=rng.uniform(-.2,.2);w=rng.uniform(.03,.2);h=rng.uniform(.03,.2);r=(x-w,y-h,x+w,y+h);a=(r[0]-.1,y);b=(r[2]+.1,y);top=r[1]-.02;p=[a,(a[0],top),(b[0],top),b]
            self.assertTrue(crosses(a,b,r));self.assertTrue(all(not crosses(u,v,r) for u,v in zip(p,p[1:])));self.assertTrue(all(u[0]==v[0] or u[1]==v[1] for u,v in zip(p,p[1:])))
            lo=[min(t[i] for t in p)-.005 for i in range(2)];hi=[max(t[i] for t in p)+.005 for i in range(2)];norm=[[(t[i]-lo[i])/(hi[i]-lo[i]) for i in range(2)] for t in p]
            for t,n in zip(p,norm):
                for i in range(2):self.assertAlmostEqual(t[i],lo[i]+n[i]*(hi[i]-lo[i]))
    def test_core_link_routing(self):
        c=read('Core/avs_core/src/deck_connector573.rs');r=read('Core/avs_core/src/deck_route578.rs');p=read('Core/avs_core/src/preview.rs');self.assertIn('Some("line_connector"|"arrow_connector"|"elbow_connector")',c);self.assertIn('v.route578=Some(route)',c);self.assertIn('deck_route578::evaluate',c);self.assertIn('obstacles.len()>24',c);self.assertIn('BinaryHeap',r);self.assertIn('boxes.iter().any',r);self.assertIn('clear(p,at(k),&boxes,None)',r);self.assertIn('route578:None',p);self.assertIn('deck_connector573::apply(project,&mut plan)',p)
    def test_preview_export_cache(self):
        g=read('Core/avs_core/src/gpu.rs');f=read('Core/avs_core/src/frame_sequence.rs');d=read('Flutter/lib/gpu_frame.dart');v=read('Core/avs_core/src/vector.rs');self.assertIn('serde_json::to_string(route)',g);self.assertIn('decode_route578(path,route)',g);self.assertIn('!r.valid()',g);self.assertIn('route578:v.route578',f);self.assertGreaterEqual(d.count("'route578':layer['route578']"),3);self.assertIn('crate::deck_route578::raster(route,shape.rgba)',v)
    def test_ui_and_pptx_fallback(self):
        d=read('Flutter/lib/deck_dock560.dart');e=read('Flutter/lib/deck_export565.dart');self.assertIn("['line_connector','arrow_connector','elbow_connector'].contains(recipe['shape'])",d);self.assertIn("!(link!=null&&shapeKind=='elbow_connector')",d);self.assertIn("v['route578'] is Map",e);self.assertIn('outline.addRect',e);self.assertIn('接続関係はAVS内のみ保持',e)
if __name__=='__main__':unittest.main(verbosity=2)
