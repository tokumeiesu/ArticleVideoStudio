"""Independent rawvideo stdin contract, not native AVS execution."""
import subprocess, tempfile, wave, struct, json
from pathlib import Path
with tempfile.TemporaryDirectory() as tmp:
 p=Path(tmp)
 for codec,fps,count in [('libx264',30,17),('libx265',25,23),('libx264',120,29)]:
  audio=p/'mix.wav';out=p/f'{codec}-{fps}.mp4'
  with wave.open(str(audio),'wb') as f:
   f.setnchannels(2);f.setsampwidth(2);f.setframerate(48000);f.writeframes(struct.pack('<hh',8192,-8192)*int((count-.4)*48000/fps))
  args=['ffmpeg','-hide_banner','-loglevel','error','-nostdin','-xerror','-n','-f','rawvideo','-pixel_format','rgba','-video_size','64x48','-framerate',str(fps),'-i','pipe:0','-protocol_whitelist','file','-i',str(audio),'-map','0:v:0','-map','1:a:0','-c:v',codec,'-preset','veryfast','-crf','20','-pix_fmt','yuv420p']+(['-tag:v','hvc1'] if codec=='libx265' else [])+['-c:a','aac','-b:a','192k','-ar','48000','-ac','2','-af','apad','-frames:v',str(count),'-t',f'{count/fps:.9f}','-movflags','+faststart','-f','mp4',str(out)]
  with subprocess.Popen(args,stdin=subprocess.PIPE,stderr=subprocess.PIPE) as f:
   for i in range(count):f.stdin.write(bytes([i*7%256,50,130,255])*(64*48))
   f.stdin.close();err=f.stderr.read();assert f.wait()==0,err
  v,a=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(out)]))['streams'];assert int(v['nb_frames'])==count and v['r_frame_rate']==f'{fps}/1';assert a['codec_name']=='aac' and abs(float(v['duration'])-float(a['duration']))<.025
  subprocess.run(['ffmpeg','-v','error','-i',str(out),'-f','null','-'],check=True)
  print(f'[PASS] actual FFmpeg raw RGBA stdin {codec} / {fps}fps / {count} frames + AAC; no PNG',flush=True)
