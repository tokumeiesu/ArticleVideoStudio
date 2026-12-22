import json,pathlib,runpy,shutil,subprocess,tempfile,unittest,struct
R=pathlib.Path(__file__).resolve().parents[1]
W=R/'Flutter/assets/environment/diffusion_job.py'
class NativeVideo443(unittest.TestCase):
 def test_request(self):
  m=runpy.run_path(str(W));d=dict(prompt='test',negative='',width=256,height=256,steps=1,seed=42,frames=5,fps=8)
  self.assertEqual(m['video_request'](d),d)
  for key,value in [('frames',1),('frames',True),('fps',0),('fps',31),('seed',-1),('width',255)]:
   with self.assertRaises(ValueError):m['video_request']({**d,key:value})
  with self.assertRaises(ValueError):m['request'](d)
 @unittest.skipUnless(shutil.which('g++') and shutil.which('ffmpeg') and shutil.which('ffprobe'),'host compiler and media tools needed')
 def test_native_writer_and_normalize(self):
  m=runpy.run_path(str(W))
  with tempfile.TemporaryDirectory() as td:
   p=pathlib.Path(td);src=p/'fixture.cpp';exe=p/'writer';raw=p/'native.avi';out=p/'playable.avi'
   src.write_text('''#include <cstdint>\n#include <vector>\nnamespace avs11 {bool avi(const char*,const uint8_t* const*,int,int,int,int,int);}\nint main(int argc,char**argv){if(argc!=2)return 2;std::vector<uint8_t> rgb(256*256*3);const uint8_t* ptr[5];for(auto &v:ptr)v=rgb.data();return avs11::avi(argv[1],ptr,5,256,256,3,8)?0:1;}''')
   subprocess.run(['g++','-O2',str(src),str(W.parent/'diffusion/AvsMediaE11.cpp'),'-lz','-o',str(exe)],check=True)
   subprocess.run([str(exe),str(raw)],check=True);m['video_check'](raw,256,256,8,5)
   with self.assertRaises(ValueError):m['video_check'](raw,256,256,9,5)
   subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-nostdin','-xerror','-n','-protocol_whitelist','file','-threads','2','-i',str(raw),'-map','0:V:0','-map','0:a:0?','-sn','-dn','-fps_mode','cfr','-c:v','mjpeg','-q:v','5','-pix_fmt','yuvj420p','-threads:v','1','-af','aresample=async=1:first_pts=0','-c:a','pcm_s16le','-ar','48000','-ac','2','-f','avi',str(out)],check=True)
   s=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_entries','stream=codec_name,width,height,nb_frames,avg_frame_rate','-of','json',str(out)]))['streams']
   self.assertEqual(len(s),1);self.assertEqual((s[0]['codec_name'],s[0]['width'],s[0]['height'],s[0]['nb_frames'],s[0]['avg_frame_rate']),('mjpeg',256,256,'5','8/1'))
   with raw.open('r+b') as f:f.truncate(raw.stat().st_size-1)
   with self.assertRaises(ValueError):m['video_check'](raw,256,256,8,5)
 def test_wiring(self):
  read=lambda x:(R/x).read_text(encoding='utf8')
  env=read('Flutter/lib/environment_diffusion.dart');ui=read('Flutter/lib/generation_docks.dart');core=read('Core/avs_core/src/lib.rs');main=read('Flutter/lib/main.dart');imp=read('Flutter/lib/media_direct_import.dart')
  for v in ['video-model.json','video-python.json','generate-video',"final out='${dir.path}/video.avi'",'meta[\'frame_count\']!=frames','if(!video443)await _select']:self.assertIn(v,env)
  for v in ['GeneratedVideoDrag443','setupDiffusion(context,model:true,localModel:file,video443:true)','generateVideo443']:self.assertIn(v,ui)
  self.assertIn('add_generated_video443',main);self.assertIn('generated video would overlap a clip',core);self.assertIn('bad=true;p.kill();return;',imp)
if __name__=='__main__':unittest.main()
