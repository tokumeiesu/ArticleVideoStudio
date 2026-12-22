"""Host reference tests; no Rust or GPU execution claimed."""
import concurrent.futures as futures
import pathlib, random, subprocess, unittest
ROOT=pathlib.Path(__file__).resolve().parents[1]
GPU=(ROOT/'Core/avs_core/src/gpu.rs').read_text()
class Batches(unittest.TestCase):
 def test_bounded_reference(self):
  rng=random.Random(333);limit=64*1024*1024
  for _ in range(5000):
   requests=[(rng.randrange(6),rng.randrange(1,32)*1024*1024) for _ in range(rng.randrange(1,33))]
   flattened=[]
   for start in range(0,len(requests),4):
    chunk=requests[start:start+4];paths=set();total=0;ready=[]
    for path,size in chunk:
     if path not in paths and total+size<=limit:
      paths.add(path);total+=size;ready.append(path)
    self.assertEqual(len(ready),len(set(ready)));self.assertLessEqual(total,limit);self.assertLessEqual(len(ready),4)
    flattened.extend(chunk)
   self.assertEqual(flattened,requests)
 def test_source_contract(self):
  for token in ('VIDEO_BATCH_LAYERS:usize=4','VIDEO_PREFETCH_BYTES:u64=64*1024*1024','scope.spawn(move||job.decode())','handle.join()','prepared.remove(&(path.to_owned(),index))','if saved==current','self.source.verify_original()?','req.layers.chunks(batch_layers)','if batch_index>0{device.poll(wgpu::Maintain::Wait);}','index+1==req.layers.len()','if result.is_err(){renderer.device.poll(wgpu::Maintain::Wait);}','out.copy_from_slice(&pixels)'):
   self.assertIn(token,GPU)
  self.assertLess(GPU.index('self.cache.prepare_videos(layers'),GPU.index('if batch_index>0{device.poll'))
  ffi=(ROOT/'Core/avs_ffi/src/lib.rs').read_text();self.assertIn('info.parallel_video_batches',ffi)
 def test_actual_parallel_avi_reference(self):
  fixture=ROOT/'Tests/avi-profile.avi'
  def decode(i):
   args=['ffmpeg','-nostdin','-v','error','-threads','1','-i',str(fixture),'-map','0:v:0','-an','-vf',f'select=eq(n\\,{i})','-frames:v','1','-threads:v','1','-pix_fmt','rgba','-f','rawvideo','pipe:1']
   return subprocess.run(args,check=True,capture_output=True,timeout=15).stdout
  serial=[decode(i) for i in range(4)]
  with futures.ThreadPoolExecutor(max_workers=4) as pool:parallel=list(pool.map(decode,range(4)))
  self.assertEqual(serial,parallel);self.assertTrue(all(serial));self.assertGreater(len(set(serial)),1)
if __name__=='__main__':unittest.main()
