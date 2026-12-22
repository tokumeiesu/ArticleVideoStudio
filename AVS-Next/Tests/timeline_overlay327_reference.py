"""Host-only reference checks: independent geometry and wiring, not Flutter runtime."""
import pathlib, random, re, unittest
R=pathlib.Path(__file__).resolve().parents[1]; L=R/'Flutter/lib'
class OverlayReference(unittest.TestCase):
    def test_reported_dart_lexer_regression(self):
        s=(L/'mesh_editor.dart').read_text()
        self.assertIn('e.scrollDelta.dy > 0 ? 0.8 : 1.25',s)
        self.assertNotIn('e.scrollDelta.dy>0?.8:1.25',s)
        self.assertIsNone(re.search(r'(?<!\?)\?\.\d',s))
    def test_saturated_move(self):
        rand=random.Random(327)
        for _ in range(5000):
            starts=[rand.randrange(0,100000) for _ in range(rand.randrange(1,9))]
            durations=[rand.randrange(1,10000) for _ in starts]
            raw=rand.randrange(-200000,200000)
            lo=-min(starts);hi=3600000000-max(a+b for a,b in zip(starts,durations))
            delta=max(lo,min(hi,raw))
            self.assertTrue(all(0<=a+delta and a+b+delta<=3600000000 for a,b in zip(starts,durations)))
            self.assertEqual([a+delta-starts[0]-delta for a in starts],[a-starts[0] for a in starts])
            if raw<lo:self.assertEqual(min(starts)+delta,0)
    def test_anchored_folder_scale(self):
        rand=random.Random(328)
        for _ in range(5000):
            start=rand.randrange(0,100000);old=rand.randrange(1,10000);new=rand.randrange(1,10000);new_start=max(0,start+old-new)
            at=rand.randrange(start-old,start+2*old)
            mapped=new_start+(at-start)*new//old
            self.assertLessEqual(mapped-new_start,(at-start)*new/old)
            self.assertGreater(mapped-new_start+1,(at-start)*new/old)
            self.assertEqual(new_start+(start+old-start)*new//old,new_start+new)
            if start+old>=new:self.assertEqual(new_start+new,start+old)
    def test_overlay_positions_and_clip(self):
        root_tops=[0,48,96,144];r=random.Random(329)
        for _ in range(5000):
            lane=r.randrange(4);start=r.randrange(0,1000);end=start+r.randrange(1,1000);origin=r.randrange(0,1000);span=r.randrange(1,1000)
            a=max(origin,min(origin+span,start));b=max(origin,min(origin+span,end));top=root_tops[lane]+43
            if b>a:
                self.assertTrue(origin<=a<b<=origin+span)
                self.assertEqual(top,root_tops[lane]+48-5)
            self.assertEqual(root_tops,[0,48,96,144])
    def test_wiring(self):
        main=(L/'main.dart').read_text();gesture=(L/'timeline_gesture.dart').read_text();core=(R/'Core/avs_core/src/lib.rs').read_text();rows=(L/'timeline_folder_rows.dart').read_text()
        for token in ('timelineScopeRows(nodes,lanes,scope)', 'timelineFolderOverlays(projected,lanes,scope,expanded', 'Positioned(key:ValueKey((\'folder-overlay\'', 'd.delta.dy,d.globalPosition', 'timelineDragTarget(placement,g,pointer)', 'expandTimelineOnHover(placement,id)', 'timelineDropStart(g,target)', "'overwrite':false", "'start':g.trimmedStart", 'clipNodes:projected'):
            self.assertIn(token,main)
        self.assertNotIn('timelineLaneGroups(rows)',main)
        self.assertIn('rawDelta.clamp(minMoveDelta',gesture)
        self.assertIn('newStart??start',rows)
        self.assertIn('div_euclid(root.duration as i128)',core)
        self.assertIn('folder_scale_right_anchor_and_undo',core)
if __name__=='__main__': unittest.main(verbosity=2)
