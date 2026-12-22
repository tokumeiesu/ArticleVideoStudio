"""Actual ffmpeg decode/normalize regression; independent RIFF inspection, not Rust/Dart execution."""
from pathlib import Path
import subprocess, tempfile, struct, json, hashlib, wave, sys
ROOT=Path(__file__).resolve().parents[1]
VF="-fps_mode"

def run(*args):
    return subprocess.check_output(['ffmpeg','-hide_banner','-loglevel','error','-nostdin',*map(str,args)],stderr=subprocess.PIPE)

def norm(src,dst,kind):
    args=['-xerror','-n','-protocol_whitelist','file','-threads','2','-i',src]
    if kind=='video':args+=['-map','0:V:0','-map','0:a:0?','-sn','-dn','-fps_mode','cfr','-c:v','mjpeg','-q:v','5','-pix_fmt','yuvj420p','-threads:v','1','-af','aresample=async=1:first_pts=0','-c:a','pcm_s16le','-ar','48000','-ac','2','-f','avi']
    else:args+=['-map','0:a:0','-vn','-sn','-dn','-c:a','pcm_s16le','-ar','48000','-ac','2','-rf64','auto','-f','wav']
    run(*args,dst)

def check_avi(p,expected_audio):
    data=p.read_bytes();u=lambda b,i:struct.unpack_from('<I',b,i)[0];h=lambda b,i:struct.unpack_from('<H',b,i)[0]
    assert data[:4]==b'RIFF' and data[8:12]==b'AVI ' and u(data,4)+8==len(data)
    def chunks(b):
        i=0
        while i<len(b):
            n=u(b,i+4);end=i+8+n;assert end+(n%2)<=len(b);yield b[i:i+4],b[i+8:end];i=end+n%2
    top=dict((v[:4],v[4:]) for t,v in chunks(data[12:]) if t==b'LIST');hd=list(chunks(top[b'hdrl']));main=next(v for t,v in hd if t==b'avih');streams=[dict(chunks(v[4:])) for t,v in hd if t==b'LIST' and v[:4]==b'strl'];assert len(streams)==1+expected_audio
    sh,sf=streams[0][b'strh'],streams[0][b'strf'];count=u(sh,32);assert sh[:8]==b'vidsMJPG' and u(sh,20)>0 and u(sh,24)>0 and count==u(main,16) and count>0 and h(sf,14)==24
    w,hgt=u(main,32),u(main,36);assert w>0 and hgt>0 and u(sf,4)==w and u(sf,8)==hgt
    packets=list(chunks(top[b'movi']));assert all(t in (b'00dc',b'00db',b'01wb',b'JUNK') for t,_ in packets)
    frames=[v for t,v in packets if t in (b'00dc',b'00db')];assert len(frames)==count and all(v.startswith(b'\xff\xd8') and v.endswith(b'\xff\xd9') for v in frames)
    pcm=b''.join(v for t,v in packets if t==b'01wb');assert bool(pcm)==expected_audio and len(pcm)%4==0
    if expected_audio:
        af=streams[1][b'strf'];assert h(af,0)==1 and h(af,2)==2 and u(af,4)==48000 and h(af,14)==16
        assert run('-i',p,'-map','0:a:0','-f','s16le','-')==pcm
    # Decode all video packets independently, check duration/frame count and seek.
    raw=run('-i',p,'-map','0:v:0','-pix_fmt','rgb24','-f','rawvideo','-');assert len(raw)==count*w*hgt*3
    assert run('-ss',str(min(.5,(count-1)*u(sh,20)/u(sh,24))),'-i',p,'-frames:v','1','-f','image2pipe','-c:v','png','-').startswith(b'\x89PNG')
    return count,w,hgt

if __name__=='__main__':
    dart=(ROOT/'Flutter/lib/media_import.dart').read_text();assert VF in dart and "'0:V:0'" in dart and "'0:a:0?'" in dart
    with tempfile.TemporaryDirectory() as tmp:
        d=Path(tmp)
        for ext,v,a in [('mp4','libx264','aac'),('mov','libx264','aac'),('mkv','libx265','aac'),('webm','libvpx-vp9','libopus'),('avi','mpeg4','libmp3lame')]:
            src=d/f'source.{ext}';out=d/f'{ext}.avi';run('-f','lavfi','-i','testsrc2=s=96x64:r=25','-f','lavfi','-i','sine=frequency=440:sample_rate=44100','-t','1.36','-c:v',v,'-threads:v','1',*(['-x265-params','pools=1:frame-threads=1:log-level=error'] if v=='libx265' else []),'-c:a',a,src)
            before=hashlib.sha256(src.read_bytes()).digest();norm(src,out,'video');count,w,h=check_avi(out,True);assert 33<=count<=36 and (w,h)==(96,64) and hashlib.sha256(src.read_bytes()).digest()==before
            print(f'[PASS] {ext} {v}/{a}: {count} frames, stereo PCM, seek, source unchanged',flush=True)
            if ext=='mp4' and '--fixtures' in sys.argv:(ROOT/'Tests/normalized-media.avi').write_bytes(out.read_bytes())
        src=d/'silent.mp4';out=d/'silent.avi';run('-f','lavfi','-i','testsrc2=s=32x24:r=24','-t','1','-c:v','libx264','-threads:v','1',src);norm(src,out,'video');assert check_avi(out,False)[0]==24
        if '--fixtures' in sys.argv:(ROOT/'Tests/normalized-silent.avi').write_bytes(out.read_bytes())
        print('[PASS] silent video (no audio stream)',flush=True)
        src=d/'long.mp4';out=d/'long.avi';run('-f','lavfi','-i','color=c=red:s=32x24:r=10','-t','65','-c:v','libx264','-threads:v','1',src);norm(src,out,'video');assert check_avi(out,False)[0]==650
        print('[PASS] 65-second video, original 10fps',flush=True)
        for ext,codec in [('mp3','libmp3lame'),('flac','flac'),('m4a','aac'),('aac','aac'),('ogg','libvorbis')]:
            src=d/f'audio.{ext}';out=d/f'{ext}.wav';run('-f','lavfi','-i','sine=frequency=440:sample_rate=44100','-t','1','-c:a',codec,src);norm(src,out,'audio')
            with wave.open(str(out),'rb') as f:assert f.getframerate()==48000 and f.getnchannels()==2 and f.getsampwidth()==2 and 45000<f.getnframes()<53000
            print(f'[PASS] {ext} audio -> 48kHz stereo PCM',flush=True)
        bad=d/'broken.mp4';bad.write_bytes(b'not video');
        try:norm(bad,d/'broken.avi','video')
        except subprocess.CalledProcessError:print('[PASS] corrupt input rejected',flush=True)
        else:raise AssertionError('invalid input accepted')
