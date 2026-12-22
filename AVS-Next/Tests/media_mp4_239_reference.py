"""Independent FFmpeg command contract; actual Kotlin WAV parser on JVM.
Not execution of Flutter, Rust GPU renderer or Android/Apple encoders.
"""
import json, subprocess, tempfile, wave, struct, shutil
from pathlib import Path
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
def run(*args):return subprocess.run(args,check=True,capture_output=True)
with tempfile.TemporaryDirectory() as t:
 p=Path(t)
 for codec,fps,count,wet in [('libx264',30,17,False),('libx265',25,23,True),('libx264',120,29,False)]:
  if not shutil.which('ffmpeg'):break
  frames=p/f'frames {codec}-{fps}';frames.mkdir();audio=p/f'{codec}-{fps}.wav';output=p/f'{codec}-{fps}.mp4'
  for i in range(count):Image.new('RGB',(64,48),(i*7%256,50,130)).save(frames/f'frame-{i:06d}.png')
  samples=int((count-.4)*48000/fps)
  if wet:
   raw=struct.pack('<ff',.25,-.25)*samples
   audio.write_bytes(b'RIFF'+struct.pack('<I',48+len(raw))+b'WAVEfmt '+struct.pack('<IHHIIHH',16,3,2,48000,384000,8,32)+b'fact'+struct.pack('<II',4,samples)+b'data'+struct.pack('<I',len(raw))+raw)
  else:
   with wave.open(str(audio),'wb') as f:f.setnchannels(2);f.setsampwidth(2);f.setframerate(48000);f.writeframes(struct.pack('<hh',8192,-8192)*samples)
  args=['ffmpeg','-hide_banner','-loglevel','error','-nostdin','-xerror','-n','-protocol_whitelist','file','-framerate',str(fps),'-start_number','0','-i',str(frames/'frame-%06d.png'),'-protocol_whitelist','file','-i',str(audio),'-map','0:v:0','-map','1:a:0','-c:v',codec,'-preset','veryfast','-crf','20','-pix_fmt','yuv420p']+(['-tag:v','hvc1'] if codec=='libx265' else [])+['-c:a','aac','-b:a','192k','-ar','48000','-ac','2','-af','apad','-frames:v',str(count),'-t',f'{count/fps:.9f}','-movflags','+faststart','-f','mp4',str(output)]
  run(*args);v,a=json.loads(run('ffprobe','-v','error','-show_streams','-of','json',str(output)).stdout)['streams']
  assert v['codec_name']==('h264' if codec=='libx264' else 'hevc') and a['codec_name']=='aac' and int(v['nb_frames'])==count and v['r_frame_rate']==f'{fps}/1'
  assert a['sample_rate']=='48000' and a['channels']==2 and abs(float(v['duration'])-float(a['duration']))<.025
  assert v['width']==64 and v['height']==48 and (not wet or v['codec_tag_string']=='hvc1');run('ffmpeg','-v','error','-i',str(output),'-f','null','-')
  print(f'[PASS] FFmpeg {codec}+AAC / {fps}fps / {count} frames / {"float32 FX" if wet else "PCM16"} / decode and duration',flush=True)
 if shutil.which('kotlinc') and shutil.which('java'):
  source=(ROOT/'Adapters/Android/AvsMp4Export.kt').read_text();begin=source.index('    private class Wave(');end=source.index('    private fun audio(',begin)
  code=source[begin:end].replace('private class Wave','class Wave',1)
  test=p/'WaveTest.kt';test.write_text('import java.io.RandomAccessFile\nimport java.nio.ByteBuffer\nimport java.nio.ByteOrder\nimport kotlin.math.roundToInt\n'+code+'''
fun main(args:Array<String>){for(i in args.indices){RandomAccessFile(args[i],"r").use{f->val w=Wave(f);check(w.frames>0);val b=ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN);w.read(b,2);b.flip();repeat(2){check(b.short.toInt()==8192);check(b.short.toInt()==-8192)};if(i==2)check(w.frames>1073741824L)}};println("[PASS] actual Kotlin Wave parser: PCM16, float32, sparse >4GiB RF64")}
''')
  paths=[p/'pcm16.wav',p/'float.wav',p/'large.rf64.wav'];raw=struct.pack('<hh',8192,-8192)*2
  with wave.open(str(paths[0]),'wb') as f:f.setnchannels(2);f.setsampwidth(2);f.setframerate(48000);f.writeframes(raw)
  data=struct.pack('<ff',.25,-.25)*2
  paths[1].write_bytes(b'RIFF'+struct.pack('<I',48+len(data))+b'WAVEfmt '+struct.pack('<IHHIIHH',16,3,2,48000,384000,8,32)+b'fact'+struct.pack('<II',4,2)+b'data'+struct.pack('<I',len(data))+data)
  size=2**32+8
  with paths[2].open('wb') as f:
   f.write(b'RF64'+struct.pack('<I',0xffffffff)+b'WAVEds64'+struct.pack('<IQQQI',28,size+72,size,size//4,0)+b'fmt '+struct.pack('<IHHIIHH',16,1,2,48000,192000,4,16)+b'data'+struct.pack('<I',0xffffffff)+raw);f.truncate(size+80)
  jar=p/'wave.jar';c=subprocess.run(['kotlinc',str(test),'-include-runtime','-d',str(jar)],capture_output=True,text=True);assert c.returncode==0,c.stderr;print(run('java','-jar',str(jar),*map(str,paths)).stdout.decode().strip())
 else:print('[SKIP] JVM Kotlin compiler unavailable')
