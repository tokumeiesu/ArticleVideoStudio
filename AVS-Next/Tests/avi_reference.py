"""Independent RIFF/AVI header and timing check, not execution of the Rust muxer.
Requires Pillow and ffmpeg/ffprobe; optional developer test only.
"""
import io,json,struct,subprocess,tempfile,pathlib
from PIL import Image

def chunk(tag,data):return tag+struct.pack('<I',len(data))+data+b'\0'*(len(data)%2)
def listing(kind,data):return chunk(b'LIST',kind+data)
def words(*v):return struct.pack('<'+'I'*len(v),*v)
def stream(kind,handler,scale,rate,length,buf,size,w=0,h=0):
 return chunk(b'strh',kind+handler+words(0,0,0,scale,rate,0,length,buf,0xffffffff,size)+struct.pack('<4H',0,0,w,h))
def make(path,fps,count):
 w,h=32,24;spf=48000//fps;vbuf=w*h*4+65536;abuf=spf*4
 main=chunk(b'avih',words(1000000//fps,vbuf*fps+192000,0,0x110,count,0,2,max(vbuf,abuf),w,h,0,0,0,0))
 video=listing(b'strl',stream(b'vids',b'MJPG',1,fps,count,vbuf,0,w,h)+chunk(b'strf',words(40,w,h)+struct.pack('<2H',1,24)+b'MJPG'+words(w*h*3,0,0,0,0)))
 audio=listing(b'strl',stream(b'auds',b'\0'*4,4,192000,count*spf,abuf,4)+chunk(b'strf',struct.pack('<HHIIHH',1,2,48000,192000,4,16)))
 movi=bytearray(b'movi');idx=bytearray();expected=bytearray()
 for i in range(count):
  j=io.BytesIO();Image.new('RGB',(w,h),(250,(20+i*20)%256,10)).save(j,format='JPEG',quality=90)
  pcm=struct.pack('<2h',1200,-1200)*spf if i<count-1 else b'\0'*abuf;expected+=pcm
  for tag,data in [(b'00dc',j.getvalue()),(b'01wb',pcm)]:
   idx+=tag+words(16,len(movi),len(data));movi+=chunk(tag,data)
 path.write_bytes(chunk(b'RIFF',b'AVI '+listing(b'hdrl',main+video+audio)+chunk(b'LIST',movi)+chunk(b'idx1',idx)))
 return bytes(expected)
if __name__=='__main__':
 with tempfile.TemporaryDirectory() as td:
  for fps in (24,30,60):
   path=pathlib.Path(td)/f'{fps}.avi';expected=make(path,fps,5)
   info=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(path)]));v,a=info['streams']
   assert v['codec_name']=='mjpeg' and v['nb_frames']=='5' and v['r_frame_rate']==f'{fps}/1'
   assert a['codec_name']=='pcm_s16le' and a['sample_rate']=='48000' and a['channels']==2
   raw=subprocess.check_output(['ffmpeg','-v','error','-i',str(path),'-map','0:a:0','-f','s16le','-'])
   assert raw==expected
   frames=subprocess.check_output(['ffmpeg','-v','error','-i',str(path),'-map','0:v:0','-pix_fmt','rgb24','-f','rawvideo','-'])
   assert len(frames)==5*32*24*3
   print(f'[PASS] independent AVI reference {fps} fps: 5 frames, {len(raw)//4} stereo sample frames, byte-exact PCM')

  path=pathlib.Path(td)/'long.avi';expected=make(path,30,1800)
  info=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(path)]));assert info['streams'][0]['nb_frames']=='1800'
  raw=subprocess.check_output(['ffmpeg','-v','error','-i',str(path),'-map','0:a:0','-f','s16le','-']);assert raw==expected and len(raw)==1800*1600*4
  frames=subprocess.check_output(['ffmpeg','-v','error','-i',str(path),'-map','0:v:0','-pix_fmt','rgb24','-f','rawvideo','-']);assert len(frames)==1800*32*24*3
  print('[PASS] independent 1800-frame AVI: 60 seconds, byte-exact PCM and all video frames decoded')
