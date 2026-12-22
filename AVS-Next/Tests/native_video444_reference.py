import pathlib, subprocess, tempfile, shutil, unittest, struct
R=pathlib.Path(__file__).resolve().parents[1]
class Video444(unittest.TestCase):
 def test_fixture(self):
  p=R/'Tests/native_dib444.avi';b=p.read_bytes();u=lambda at:struct.unpack_from('<I',b,at)[0]
  self.assertEqual((u(64),u(68),u(48),u(132)),(2,2,2,8));self.assertEqual(b[108:116],b'vidsDIB ');self.assertEqual(len(b),u(4)+8)
  for i in range(2):
   off=224+24*i;self.assertEqual(b[off:off+4],b'00db');self.assertEqual(u(off+4),16);self.assertEqual(u(280+i*16+8),4+24*i)
  if shutil.which('ffmpeg'):
   rgb=subprocess.check_output(['ffmpeg','-v','error','-i',str(p),'-f','rawvideo','-pix_fmt','rgb24','-'])
   self.assertEqual(rgb,bytes([255,0,0,0,255,0,0,0,255,255,255,255,0,0,0,255,255,0,0,255,255,255,0,255]))
 @unittest.skipUnless(shutil.which('g++'),'host C++ required')
 def test_bridge_real_compilation_with_mock_inference(self):
  # Test the actual mobile job wrappers with a mock SD entry point, not model inference.
  stub='''#include <cstdint>\n#include <cstdio>\n#include <cstring>\n#include <string>\nusing P=void(*)(int,int);\nextern "C" int avs_diffusion_e11_backend(const char* p,char* o,int n){snprintf(o,n,"%s",strcmp(p,"vulkan")==0?"vulkan0":p);return 0;}\nextern "C" void avs_diffusion_e11_reset(){}\nextern "C" void avs_diffusion_e11_cancel(){}\nextern "C" int avs_diffusion_e11_run(const char*,const char*,const char*,const char*,const char*,const char*,int,int,int,int64_t,int frames,int fps,int,const char*,const char* out,P,char*,int){if(frames>1&&fps!=8)return -1;auto f=fopen(out,"wb");if(!f)return -1;fputs("test",f);fclose(f);return frames;}\nextern "C" int avs_diffusion_graph_run(const char*,const char*,const char*,const char*,const char*,const char*,int,int,int,int64_t,int frames,int,int,const char*,const char* out,P,char*,int,float,int,int){auto f=fopen(out,"wb");if(!f)return -1;fclose(f);return frames;}\n'''
  for abi,src in [(289,'Adapters/Android/AvsDiffusionJob289.cpp'),(290,'Core/native_diffusion/AvsDiffusionJob290.cpp')]:
   with tempfile.TemporaryDirectory() as td:
    import ctypes as c
    d=pathlib.Path(td);(d/'stub.cpp').write_text(stub);so=d/'test.so';subprocess.run(['g++','-std=c++17','-shared','-fPIC','-pthread',str(R/src),str(d/'stub.cpp'),'-o',str(so)],check=True)
    lib=c.CDLL(str(so));video=getattr(lib,f'avs_diffusion_video444_{abi}');image=getattr(lib,f'avs_diffusion_job{abi}');p=[c.c_char_p]*(5+(abi==290));video.argtypes=p+[c.c_int]*3+[c.c_int64]+[c.c_int]*3+[c.c_char_p,c.c_int];image.argtypes=p+[c.c_int]*3+[c.c_int64,c.c_int,c.c_int,c.c_float,c.c_int,c.c_int,c.c_char_p,c.c_int]
    out=d/'result';marker=d/'cancel';err=c.create_string_buffer(4096);args=[b'model',b'prompt',b'',str(out).encode(),str(marker).encode()]+([b'vulkan'] if abi==290 else [])+[256,256,1,42,2]
    self.assertEqual(video(*args,5,8,err,4096),5);self.assertTrue(out.is_file());out.unlink()
    self.assertEqual(image(*args,0,7.0,0,0,err,4096),1);self.assertTrue(out.is_file());out.unlink()
    self.assertEqual(video(*args,5,9,err,4096),-1);self.assertFalse(out.exists());marker.touch();self.assertEqual(video(*args,5,8,err,4096),-1);self.assertFalse(out.exists())
 def test_connections(self):
  read=lambda p:(R/p).read_text()
  core=read('Core/avs_core/src/video.rs');self.assertIn('open_native_dib444',core);self.assertIn('dib_rgb444',core)
  self.assertIn('video-selection444.json',read('Flutter/lib/bundled_diffusion.dart'));self.assertIn('generateBundledVideo444',read('Flutter/lib/environment_diffusion.dart'));self.assertNotIn('mediaNormalizeArgs(raw,out',read('Flutter/lib/environment_diffusion.dart'));self.assertIn('avs_diffusion_video444_290',read('Adapters/iOS/Diffusion290.cmake.txt'))
if __name__=='__main__':unittest.main()
