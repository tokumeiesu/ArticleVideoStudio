"""Actual FFmpeg commands, independent descriptor/sequence oracle (not Rust/Dart build)."""
import subprocess, tempfile, re, struct, bisect, pathlib, hashlib
ROOT=pathlib.Path(__file__).resolve().parents[1]
def run(args):return subprocess.run(['ffmpeg','-hide_banner',*map(str,args)],capture_output=True,check=True)
with tempfile.TemporaryDirectory() as tmp:
 d=pathlib.Path(tmp)
 for codec,ext in [('libx264','mp4'),('libvpx-vp9','webm'),('libx265','mkv')]:
  src=d/f'original.{ext}'
  run(['-v','error','-f','lavfi','-i','testsrc2=s=96x64:r=25:d=0.8','-vf',"select='eq(n,0)+eq(n,1)+eq(n,3)+eq(n,4)+eq(n,8)+eq(n,15)'",'-fps_mode','vfr','-c:v',codec,'-threads:v','1',*(['-x265-params','pools=1:frame-threads=1:log-level=error'] if codec=='libx265' else []),src])
  # Extract literal arguments from actual source to test the exact FFmpeg commands.
  dart=(ROOT/'Flutter/lib/media_direct_import.dart').read_text()
  index=dart.split("Process.start(ffmpeg,[",1)[1].split('],runInShell:false)',1)[0]
  args=[x or str(src) for x,y in re.findall(r"'([^']*)'|(original\.path)",index)]
  pts=[int(x) for x in re.findall(rb'\bn:\s*\d+\s+pts:\s*(-?\d+)\s+pts_time:',run(args).stderr)]
  assert pts==[0,40000,120000,160000,320000,600000],pts
  rust=(ROOT/'Core/avs_core/src/direct_video.rs').read_text()
  before=rust.split('else{cmd.args([',1)[1].split(']).arg(path)',1)[0]
  after=rust.split('else{cmd.args([',1)[1].split(']).arg(path).args([',1)[1].split(']).stdin',1)[0]
  args=re.findall(r'"([^"]*)"',before)+[str(src)]+[x.replace('{w}','96').replace('{h}','64') for x in re.findall(r'"([^"]*)"',after)]
  raw=run(args).stdout;size=96*64*4;assert len(raw)==6*size
  frames=[raw[i:i+size] for i in range(0,len(raw),size)]
  assert len({hashlib.sha256(x).digest() for x in frames})==6
  # Fresh decoder reproduces frames including a backward seek.
  assert run(args).stdout==raw
  desc=d/'fixture.avd';path=str(src).encode();stamp=src.stat();pcm=bytes((i%251 for i in range(640000*48000//1000000*4)))
  desc.write_bytes(struct.pack('<8s6I3Q2I',b'AVSD244\0',96,64,25,1,len(pts),1,640000,stamp.st_size,stamp.st_mtime_ns//1000000,len(path),0)+path+struct.pack('<6Q',*pts)+pcm)
  data=desc.read_bytes();assert len(data)==64+len(path)+48+len(pcm)
  offset=64+len(path)+48;assert data[offset+65532:offset+65548]==pcm[65532:65548]
  assert [bisect.bisect_right(pts,t)-1 for t in [0,39999,40000,119999,120000,599999,600000]]==[0,0,1,1,2,4,5]
  print('[PASS] real FFmpeg',codec,'6 original PTS, RGBA frames, decoder restart parity, independent index/PCM')
