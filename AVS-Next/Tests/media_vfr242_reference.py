"""Real FFmpeg PTS/packet protocol checks; independent AVV wire reference.
Rust integration tests live in video.rs; Dart and SDK execution are separate.
"""
from pathlib import Path
import tempfile,subprocess,re,struct,json,bisect,shutil
ROOT=Path(__file__).resolve().parents[1]

def run(*args):
    return subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-nostdin',*map(str,args)],check=True,capture_output=True)

def ffprobe(path,*args):
    return json.loads(subprocess.check_output(['ffprobe','-v','error',*args,'-of','json',str(path)]))

def packets(p):
    with p.open('rb') as f:
        while True:
            assert f.readline()==b'--ffmpeg\r\n'
            line=f.readline()
            if not line:return
            assert line.lower()==b'content-type: image/jpeg\r\n'
            n=int(f.readline().split(b':',1)[1]);assert f.readline()==b'\r\n'
            jpeg=f.read(n);assert len(jpeg)==n and jpeg[:2]==b'\xff\xd8' and jpeg[-2:]==b'\xff\xd9' and f.readline()==b'\r\n'
            yield jpeg

def scan(p):
    with p.open('rb') as f:
        magic,w,h,fps,scale,count,audio,end=struct.unpack('<8s6IQ',f.read(40));assert magic==b'AVSJ242\0' and w*h>0 and fps>0 and scale>0 and count>0 and audio in (0,1) and end>0
        pts=[];loc=[]
        for _ in range(count):
            t,n=struct.unpack('<QI',f.read(12));assert 4<=n<=128*1024*1024 and 0<=t<end and (not pts or pts[-1]<=t);pts.append(t);loc.append(f.tell());assert f.read(2)==b'\xff\xd8';f.seek(n-4,1);assert f.read(2)==b'\xff\xd9'
        pcm_at=f.tell();f.seek(0,2);assert f.tell()==pcm_at+((end*48000+999999)//1000000*4 if audio else 0)
        return pts,loc,pcm_at

with tempfile.TemporaryDirectory() as temp:
    d=Path(temp)
    source=(ROOT/'Flutter/lib/media_vfr_import.dart').read_text()
    # Extract actual argument literals from the production Dart function.
    block=source.split('List<String> vfrFrameArgs',1)[1].split('];',1)[0].split('=>[',1)[1]
    tokens=re.findall(r"'([^']*)'|\b(input|output)\b",block)
    for codec,ext in [('libx264','mp4'),('libvpx-vp9','webm'),('libx265','mkv')]:
        src=d/f'in.{ext}';out=d/f'out-{ext}.mpjpeg';cache=d/f'{ext}.avv'
        run('-f','lavfi','-i','testsrc2=s=96x64:r=25:d=0.8','-vf',"select='eq(n,0)+eq(n,1)+eq(n,3)+eq(n,4)+eq(n,8)+eq(n,15)'",'-fps_mode','vfr','-c:v',codec,'-threads:v','1',*(['-x265-params','pools=1:frame-threads=1:log-level=error'] if codec=='libx265' else []),src)
        cmd=['ffmpeg',*[lit if lit else str(src if var=='input' else out) for lit,var in tokens]]
        res=subprocess.run(cmd,check=True,capture_output=True,text=True)
        actual=[int(m.group(1)) for m in re.finditer(r'\bn:\s*\d+\s+pts:\s*(-?\d+)\s+pts_time:',res.stderr)]
        expected=[round(float(f['best_effort_timestamp_time'])*1e6) for f in ffprobe(src,'-select_streams','v:0','-show_frames','-show_entries','frame=best_effort_timestamp_time')['frames']]
        assert actual==expected==[0,40000,120000,160000,320000,600000],(codec,actual,expected)
        images=list(packets(out));assert len(images)==len(actual)
        # Independent AVV binary fixture: include PCM to exercise sample offsets.
        end=640000;pcm=bytes((i%251 for i in range((end*48000+999999)//1000000*4)))
        with cache.open('wb') as f:
            f.write(struct.pack('<8s6IQ',b'AVSJ242\0',96,64,25,1,len(actual),1,end))
            for t,jpeg in zip(actual,images):f.write(struct.pack('<QI',t,len(jpeg)));f.write(jpeg)
            f.write(pcm)
        pts,loc,pcm_at=scan(cache);assert pts==actual
        assert [bisect.bisect_right(pts,t)-1 for t in (0,39999,40000,119999,120000,599999,600000)]==[0,0,1,1,2,4,5]
        with cache.open('rb') as f:
            f.seek(pcm_at+65532);assert f.read(16)==pcm[65532:65548]
            f.seek(loc[-1]);jpeg=f.read(len(images[-1]));assert jpeg==images[-1]
        last=d/'last.jpg';last.write_bytes(jpeg);assert len(run('-i',last,'-f','rawvideo','-pix_fmt','rgb24','-').stdout)==96*64*3
        print(f'[PASS] actual FFmpeg {codec}: 6 original irregular PTS and JPEG packets, no CFR duplication; independent AVV seek/PCM')
        with cache.open('ab') as f:f.write(b'X')
        try:scan(cache)
        except AssertionError:pass
        else:raise AssertionError('invalid trailing PCM accepted')
    print('[PASS] independent AVV malformed length rejection')
    kotlin=shutil.which('kotlinc')
    if kotlin:
        native=(ROOT/'Adapters/Android/AvsMediaVideo.kt').read_text();line=next(x.strip() for x in native.splitlines() if x.strip().startswith('fun header(n:Int,end:Long)'))
        code='import java.nio.ByteBuffer\nimport java.nio.ByteOrder\nimport java.io.File\nfun main(args:Array<String>){val width=96;val height=64;val fps=24000L;val scale=1001L;val hasAudio=true;'+line+'\nFile(args[0]).writeBytes(header(6,640000L))}\n'
        (d/'Header.kt').write_text(code);subprocess.run([kotlin,str(d/'Header.kt'),'-include-runtime','-d',str(d/'test.jar')],check=True);subprocess.run(['java','-jar',str(d/'test.jar'),str(d/'header')],check=True)
        assert (d/'header').read_bytes()==struct.pack('<8s6IQ',b'AVSJ242\0',96,64,24000,1001,6,1,640000)
        print('[PASS] Kotlin actual AVV header writer compiled and matched 40-byte contract')
    else:print('[SKIP] Kotlin unavailable')
