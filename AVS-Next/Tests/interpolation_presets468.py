"""Execute actual FFmpeg arguments derived from the Dart implementation.
Dart UI/store connections are static checks; SDK tests are separate."""
import json, re, shutil, subprocess, tempfile, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
LIB=ROOT/'Flutter/lib'
def run(*a, data=None):
 return subprocess.run(a,input=data,stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=True).stdout
def args(input,output,fps,duration):
 src=(LIB/'video_interpolation468.dart').read_text()
 body=src.split('List<String> interpolationArgs468',1)[1].split('return [',1)[1].split('];',1)[0]
 tokens=re.findall(r"'([^']*)'|\b(input|output|seconds)\b",body)
 values={'input':str(input),'output':str(output),'seconds':f'{duration:.6f}'}
 return [a.replace('$fps',str(fps)).replace('$seconds',values['seconds']) if a else values[b] for a,b in tokens]
class Verify(unittest.TestCase):
 @unittest.skipUnless(shutil.which('ffmpeg') and shutil.which('ffprobe'),'FFmpeg unavailable')
 def test_real_motion(self):
  with tempfile.TemporaryDirectory() as tmp:
   p=Path(tmp);source=p/'moving.mkv';duration=1.2;w,h=96,64
   raw=bytearray()
   for i in range(12):
    for y in range(h):
     for x in range(w):
      v=235 if 8+i*4<=x<26+i*4 and 20<=y<44 else 16
      raw.extend([v]*3)
   run('ffmpeg','-v','error','-f','rawvideo','-pixel_format','rgb24','-video_size',f'{w}x{h}','-framerate','10','-i','pipe:0','-f','lavfi','-i','sine=frequency=440:sample_rate=48000','-t',str(duration),'-c:v','ffv1','-c:a','pcm_s16le',str(source),data=raw)
   for fps in (30,60):
    dest=p/f'out{fps}.mkv';run('ffmpeg',*args(source,dest,fps,duration))
    info=json.loads(run('ffprobe','-v','error','-count_frames','-show_streams','-show_format','-of','json',str(dest)))
    video=next(s for s in info['streams'] if s['codec_type']=='video');audio=next(s for s in info['streams'] if s['codec_type']=='audio')
    self.assertEqual(video['avg_frame_rate'],f'{fps}/1');self.assertEqual(int(video['nb_read_frames']),round(duration*fps));self.assertEqual(audio['sample_rate'],'48000');self.assertAlmostEqual(float(info['format']['duration']),duration,places=2)
    pixels=run('ffmpeg','-v','error','-i',str(dest),'-map','0:v:0','-pix_fmt','gray','-f','rawvideo','pipe:1')
    # A repeated input frame has centroid x = 16.5+4*i. Distinct intermediate positions prove actual motion synthesis, not only a new FPS header.
    centers=[]
    for i in range(0,len(pixels),w*h):
     xs=[j%w for j,v in enumerate(pixels[i:i+w*h]) if v>160]
     if xs:centers.append(sum(xs)/len(xs))
    intermediate=[v for v in centers if min(abs(v-(16.5+4*j)) for j in range(12))>.3]
    self.assertGreater(len(intermediate),5);print(f'actual {fps}fps: {len(centers)} frames, {len(intermediate)} intermediate positions, audio retained')
 def test_connections(self):
  dock=(LIB/'generation_docks.dart').read_text();store=(LIB/'workflow_presets468.dart').read_text();main=(LIB/'main.dart').read_text();prop=(LIB/'property_docks.dart').read_text()
  self.assertNotIn('MusicGenerationPanel463()',dock);self.assertIn('WorkflowPresetDialog469(canEdit:canEdit',dock);self.assertIn('workflow468==widget.graphMode',dock)
  for v in ['ACE-Step 1.5','MiniMax-Music3','YuE2','MuLa Labs / HeartMuLa','Stable Audio','parseGraph435','checkGraph435','createTemp','followLinks:false','ComfyPresets'] : self.assertIn(v,store)
  for v in ['interpolateMedia468(File(path)','importPoolFile(XFile(output.path),batch:batch)','checkPoolImport454(batch)','MediaCancel455'] : self.assertIn(v,main)
  self.assertIn('DD-FG／ZeroFGは未接続',prop)
  ai=(LIB/'ai_production.dart').read_text();self.assertIn('generatedImages.where((v)=>v.workflow468!=workflow468)',ai);self.assertEqual(ai.count('images.insertAll(0,generatedImages.where((v)=>!v.workflow468))'),2)
if __name__=='__main__':unittest.main()
