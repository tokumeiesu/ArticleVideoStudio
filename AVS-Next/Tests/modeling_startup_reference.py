"""Host-only startup UI reference and wiring guard; not a Flutter/Rust runtime test."""
import math, pathlib, unittest
R=pathlib.Path(__file__).resolve().parents[1];L=R/'Flutter/lib'
class Startup(unittest.TestCase):
 def test_startup_world_projection(self):
  # independent calculation of the initial guide centers, 16:9 and 4:3 work areas
  for w,h in [(1280,640),(850,550),(620,480)]:
   scale=92*min(w/960,h/540)*.85
   def project(x,y,z):
    a,b=map(math.radians,(35,25));x,y,z=x,z,-y
    a1=x*math.cos(a)+z*math.sin(a);d=-x*math.sin(a)+z*math.cos(a)
    return w/2+a1*scale,h/2-(y*math.cos(b)-d*math.sin(b))*scale
   for p in [(0,-6,3),(3,-1,2.5),(0,0,0)]:
    x,y=project(*p);self.assertTrue(0<x<w and 0<y<h,(w,h,p,x,y))
 def test_startup_one_shot_and_core_folder(self):
  main=(L/'main.dart').read_text();core=(R/'Core/avs_core/src/lib.rs').read_text()
  self.assertIn("if(!modelingStartupPending||nodes.isNotEmpty)return;",main)
  self.assertNotIn("modelingStartupPending=false;createModelingPrimitive('cube');",main)
  startup=main.split('void scheduleModelingStartup()',1)[1].split('void createModelingPrimitive',1)[0]
  self.assertIn("'op':'add_folder'",startup);self.assertIn("'folder_kind':'scene'",startup);self.assertNotIn('createModelingPrimitive(',startup)
  self.assertIn('ifparent.is_none()',core.replace(' ',''))
  self.assertIn('"scene_render_v1":settings',core)
  self.assertIn('scene_pose::LightKind::Point,location:[3.,-1.,2.5]',core)
 def test_empty_scene_and_existing_command_routing(self):
  dock=(L/'modeling_docks.dart').read_text();mesh=(L/'mesh_editor.dart').read_text()
  self.assertNotIn('新規シーンに立方体を追加',dock)
  self.assertIn('EmptySceneViewport(settings:',dock)
  self.assertIn('workbenchAddMenu:addMenu()',dock)
  self.assertIn("'op':'set_scene_render'",dock)
  self.assertIn("widget.onCameraView!.call()",mesh)
  self.assertIn('ModelingSceneGuides(widget.workbenchSceneSettings!',mesh)
if __name__=='__main__':unittest.main(verbosity=2)
