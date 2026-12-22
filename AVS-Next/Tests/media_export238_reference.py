"""Independent format-contract validation, not execution of Rust/native code."""
import struct, subprocess, tempfile, json, io
from pathlib import Path
from PIL import Image
from avi_reference import chunk,listing,words,stream

def make(path,rate,scale,count,per_segment):
    w,h=32,24;cap=16;vbuf=w*h*4+65536;abuf=(48000*scale+rate-1)//rate*4
    def superidx(tag):return chunk(b'indx',struct.pack('<HBBI4sIII',4,0,0,0,tag,0,0,0)+bytes(cap*16))
    main=chunk(b'avih',words(1000000*scale//rate,vbuf*((rate+scale-1)//scale)+192000,0,0x110,count,0,2,max(vbuf,abuf),w,h,0,0,0,0))
    video=listing(b'strl',stream(b'vids',b'MJPG',scale,rate,count,vbuf,0,w,h)+chunk(b'strf',words(40,w,h)+struct.pack('<2H',1,24)+b'MJPG'+words(w*h*3,0,0,0,0))+superidx(b'00dc'))
    audio=listing(b'strl',stream(b'auds',bytes(4),4,192000,count*48000*scale//rate,abuf,4)+chunk(b'strf',struct.pack('<HHIIHH',1,2,48000,192000,4,16))+superidx(b'01wb'))
    hdr=listing(b'hdrl',main+video+audio+listing(b'odml',chunk(b'dmlh',words(count)+bytes(244))))
    superentries=[[],[]];expected=bytearray();out=bytearray()
    for first in range(0,count,per_segment):
        hd=hdr if first==0 else b'';movi=bytearray(b'movi');entries=[]
        for n in range(first,min(first+per_segment,count)):
            j=io.BytesIO();Image.new('RGB',(w,h),(n*7%256,n*31%256,30)).save(j,format='JPEG',quality=90)
            spf=(n+1)*48000*scale//rate-n*48000*scale//rate;pcm=struct.pack('<2h',n%1000,-(n%1000))*spf;expected+=pcm
            for tag,data in ((b'00dc',j.getvalue()),(b'01wb',pcm)):
                entries.append((tag,len(movi),len(data)));movi+=chunk(tag,data)
        base=len(out)+12+len(hd)+8
        body=bytearray((b'AVI ' if first==0 else b'AVIX')+hd+chunk(b'LIST',movi))
        if first==0:body+=chunk(b'idx1',b''.join(t+words(16,o,n) for t,o,n in entries))
        for i,(tag,ix) in enumerate(((b'00dc',b'ix00'),(b'01wb',b'ix01'))):
            subset=[(o,n) for t,o,n in entries if t==tag];data=struct.pack('<HBBI4sQI',2,0,1,len(subset),tag,base,0)+b''.join(words(o+8,n) for o,n in subset)
            packet=chunk(ix,data);superentries[i].append((len(out)+8+len(body),len(packet),len(subset) if i==0 else sum(n//4 for _,n in subset)));body+=packet
        out+=chunk(b'RIFF',body)
    cursor=0
    for entries in superentries:
        p=out.index(b'indx',cursor)+12;struct.pack_into('<I',out,p,len(entries));cursor=p+20
        for i,e in enumerate(entries):struct.pack_into('<QII',out,cursor+16*i,*e)
    path.write_bytes(out);return expected

if __name__=='__main__':
 with tempfile.TemporaryDirectory() as tmp:
  p=Path(tmp)/'multi.avi';expected=make(p,24000,1001,97,20)
  probe=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(p)]));v,a=probe['streams'];assert v['r_frame_rate']=='24000/1001' and int(v['nb_frames'])==97 and a['codec_name']=='pcm_s16le'
  raw=subprocess.check_output(['ffmpeg','-v','error','-i',str(p),'-map','0:a:0','-f','s16le','-']);assert raw==expected,(len(raw),len(expected))
  frames=subprocess.check_output(['ffmpeg','-v','error','-i',str(p),'-map','0:v:0','-pix_fmt','rgb24','-f','rawvideo','-']);assert len(frames)==97*32*24*3
  seek=subprocess.check_output(['ffmpeg','-v','error','-ss','3.2','-i',str(p),'-map','0:v:0','-frames:v','1','-pix_fmt','rgb24','-f','rawvideo','-']);assert len(seek)==32*24*3
  print('[PASS] independent OpenDML contract: 5 RIFF segments, 97 frames at 24000/1001, byte-exact PCM, late seek')
