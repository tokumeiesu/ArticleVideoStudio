"""Independent FFmpeg regression. Does not execute Rust, Flutter or mobile code."""
import json, subprocess, tempfile, struct
from pathlib import Path
from fractions import Fraction
from media_compat_reference import norm,run

def probe(path):
    return json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-of','json',str(path)]))['streams']

with tempfile.TemporaryDirectory() as tmp:
    d=Path(tmp)
    for size,fps in [('3840x2160','60'),('1280x720','24000/1001'),('1280x720','120')]:
        src=d/'source.mp4';out=d/'out.avi'
        run('-f','lavfi','-i',f'color=c=blue:s={size}:r={fps}','-t','.12'.replace('.12','0.12'),'-c:v','libx264','-threads','2',src)
        norm(src,out,'video');v=probe(out)[0];w,h=map(int,size.split('x'));assert (v['width'],v['height'])==(w,h) and Fraction(v['avg_frame_rate'])==Fraction(fps),v
        assert run('-i',out,'-frames:v','1','-c:v','mjpeg','-f','image2pipe','-').startswith(b'\xff\xd8')
        print(f'[PASS] {size} / {fps} fps preserved, actual FFmpeg decode',flush=True);src.unlink();out.unlink()
    src=d/'long.mp4';out=d/'long.avi'
    run('-f','lavfi','-i','color=c=red:s=32x24:r=60','-f','lavfi','-i','anullsrc=r=48000:cl=stereo','-t','360','-c:v','libx264','-threads:v','1','-c:a','aac',src)
    norm(src,out,'video');v,a=probe(out);assert int(v['nb_frames'])==21600 and int(a['nb_frames'])*4>64*1024*1024
    assert run('-ss','355','-i',out,'-t','0.1','-map','0:a:0','-f','s16le','-')==bytes(19200)
    print('[PASS] 360s / 21600 frames / 69,120,000 bytes PCM; seek near end',flush=True)
    # Real RF64 muxer, force header on a short source to avoid allocating 4 GiB.
    wav=d/'forced.wav';run('-f','lavfi','-i','anullsrc=r=48000:cl=stereo','-t','1','-c:a','pcm_s16le','-rf64','always',wav)
    with wav.open('rb') as f:
        h=f.read(48);assert h[:4]==b'RF64' and h[12:16]==b'ds64' and struct.unpack_from('<Q',h,28)[0]==192000
    print('[PASS] FFmpeg RF64 header and 64-bit PCM length',flush=True)
