"""Independent numerical references and source-wiring checks, not runtime UI/GPU tests."""
import math,random,pathlib,unittest
ROOT=pathlib.Path(__file__).resolve().parents[1]
class References(unittest.TestCase):
 def test_orbit_light_distance_and_power(self):
  rng=random.Random(326)
  for _ in range(5000):
   a,b=[rng.uniform(-math.pi,math.pi) for _ in range(2)];fit=rng.uniform(.1,5);power=rng.uniform(10,4000)
   v=[rng.uniform(-10,10) for _ in range(3)];w=[rng.uniform(-10,10) for _ in range(3)]
   def rot(p):
    x,y,z=p[0],p[2],-p[1];q=x*math.cos(a)+z*math.sin(a);z=-x*math.sin(a)+z*math.cos(a);return q,y*math.cos(b)-z*math.sin(b),y*math.sin(b)+z*math.cos(b)
   p,q=rot(v),rot(w);d2=sum((x-y)**2 for x,y in zip(v,w));d3=sum(((x-y)*fit)**2 for x,y in zip(p,q))
   self.assertAlmostEqual(d3/(fit*fit),d2,places=9);self.assertAlmostEqual(power*fit*fit/d3,power/d2,places=9)
 def test_camera_copy_keeps_lighting(self):
  camera_fields=['location','rotation','perspective','fov','ortho_scale','near','far'];current={k:0 for k in camera_fields};current.update(ambient=.25,light_strength=1,extra_lights=[1,2]);other={**{k:1 for k in camera_fields},'ambient':.9,'light_strength':4,'extra_lights':[]};updated={**current,**{k:other[k] for k in camera_fields}}
  self.assertEqual(updated['ambient'],.25);self.assertEqual(updated['extra_lights'],[1,2]);self.assertTrue(all(updated[k]==1 for k in camera_fields))
  rs=(ROOT/'Core/avs_core/src/scene_pose.rs').read_text();start=rs.index('fn copy_camera(');end=rs.index('\npub(crate)',start);copy=rs[start:end];self.assertTrue(all('target.'+k+'=source.'+k in copy for k in camera_fields));self.assertNotIn('target.ambient',copy);self.assertNotIn('target.extra_lights',copy)
 def test_connected_paths(self):
  lib=ROOT/'Flutter/lib';d=(lib/'modeling_docks.dart').read_text();s=(lib/'modeling_scene.dart').read_text();m=(lib/'mesh_editor.dart').read_text();core=(ROOT/'Core/avs_core/src/lib.rs').read_text();gpu=(ROOT/'Core/avs_core/src/mesh.rs').read_text();shader=(ROOT/'Core/avs_core/src/gpu_mesh.wgsl').read_text()
  self.assertIn('EditSceneCamera{folder,name,action,new_name,settings,expected_revision}',core);self.assertIn("'action':'update'",s);self.assertIn("cameraName:_aux=='camera'",d);self.assertIn('camera_guides',d);self.assertIn('workbenchWorld:SceneRenderPanel',d);self.assertIn('updateModal(point)',m);self.assertIn('endModal(cancel:!modalValid)',m);self.assertIn('lighting:sceneLighting?',s);self.assertIn('l.power*fit*fit',gpu);self.assertEqual(shader.count('settings.camera.w==0.25'),2)
if __name__=='__main__':unittest.main(verbosity=2)
