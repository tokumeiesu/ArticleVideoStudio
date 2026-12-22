"""Host-only arithmetic and source connection checks (not Flutter/Rust/GPU execution)."""
import math,random,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def dims(w,h,p,preview):
 w,h=max(1,(w*p+50)//100),max(1,(h*p+50)//100);m=max(w,h)
 return (max(1,(w*960+m//2)//m),max(1,(h*960+m//2)//m)) if preview and m>960 else (w,h)
class Output(unittest.TestCase):
 def test_sizes_and_projection(self):
  self.assertEqual(dims(1080,1920,100,True),(540,960));self.assertEqual(dims(1920,1080,50,False),(960,540));self.assertEqual(dims(1,1,1,True),(1,1))
  rng=random.Random(331)
  for _ in range(5000):
   w,h,p=rng.randint(1,1920),rng.randint(1,1920),rng.randint(1,100)
   a,b=dims(w,h,p,False);c,d=dims(w,h,p,True)
   self.assertTrue(1<=a<=1920 and 1<=b<=1920 and 1<=c<=960 and 1<=d<=960)
   aspect=c/d;fov=rng.uniform(5,150);scale=rng.uniform(.1,1000);depth=rng.uniform(.1,1000);u,v=rng.uniform(-1,1),rng.uniform(-1,1)
   for perspective in [True,False]:
    sx=1/math.tan(math.radians(fov)/2) if perspective else 2/scale;sy=sx*aspect;q=depth if perspective else 1
    x,y=u*q/sx,v*q/sy
    self.assertAlmostEqual(x*sx/q,u,places=10);self.assertAlmostEqual(y*sy/q,v,places=10)
 def test_padded_rows(self):
  for w in range(1,1921):
   row=w*4;pitch=(row+255)//256*256
   self.assertEqual(pitch%256,0);self.assertTrue(row<=pitch<row+256)
   self.assertLessEqual((1920*w+63)//64,65535)
  for w,h in [(1,2),(101,31),(1080,1080),(1920,1080)]:
   row=w*4;pitch=(row+255)//256*256
   padded=b''.join(bytes([y%256])*row+b'\xff'*(pitch-row) for y in range(h))
   packed=b''.join(padded[y*pitch:y*pitch+row] for y in range(h))
   self.assertEqual(len(packed),w*h*4);self.assertEqual(packed,b''.join(bytes([y%256])*row for y in range(h)))
 def test_actual_native_and_ui_wiring(self):
  read=lambda path:(ROOT/path).read_text()
  gpu=read('Core/avs_core/src/gpu.rs');raster=read('Core/avs_core/src/gpu_mesh.rs');mesh=read('Core/avs_core/src/mesh.rs');pose=read('Core/avs_core/src/scene_pose.rs');engine=read('Core/avs_core/src/lib.rs');scene=read('Flutter/lib/modeling_scene.dart');editor=read('Flutter/lib/mesh_editor.dart');docks=read('Flutter/lib/modeling_docks.dart')
  for text,terms in [(gpu,['scene_geometry_aspect(scene,req.width as f64/req.height as f64)','raster_bytes_at(&self.device,&self.queue,&payload,req.width,req.height)']), (raster,['let row=width*4','bytes_per_row:Some(pitch)','y*pitch as u64,&output,y*row as u64','(width*height+63)/64']), (mesh,['camera.projection_aspect(aspect)','c.projection_aspect(aspect)']), (pose,['scene_output_v1','dimensions(true)','scene_pick_mode_aspect','scene_pick_element_aspect']), (engine,['Command::SetSceneOutput','scene_pose::set_output']), (scene,['dimensions(preview:!render)','width:size.$1,height:size.$2','set_scene_output','aspectRatio:camera?outputSize.$1/outputSize.$2:16/9']), (editor,["(7,'出力',Icons.print_outlined)",'project(widget.workbenchOutput)']), (docks,['workbenchOutput:SceneOutputPanel'])]:
   for term in terms:self.assertIn(term,text)
if __name__=='__main__':unittest.main()
