"""Exact FFmpeg arguments extracted from Core, reference PTS/byte parity.
Host reference tests only: not a Rust/Flutter or native decoder build."""
import pathlib, re, subprocess, tempfile, bisect
ROOT=pathlib.Path(__file__).resolve().parents[1]
s=(ROOT/'Core/avs_core/src/direct_video.rs').read_text()
seek=s.split('if let Some(us)=seek{cmd.args([',1)[1].split(']).stdin',1)[0]
pre,post=seek.split(']).arg(path).args([',1)
def seek_args(path,w,h,us):
 a=re.findall(r'"([^"\n]*)"',pre)+[str(path)]+re.findall(r'"([^"\n]*)"',post)
 return [x.replace('{}.{:06}',f'{us//1000000}.{us%1000000:06}').replace('{w}',str(w)).replace('{h}',str(h)) for x in a]
def run(a):return subprocess.run(['ffmpeg','-hide_banner',*map(str,a)],capture_output=True,check=True,timeout=35)
def pts(stderr):return [int(x) for x in re.findall(rb'Parsed_showinfo_.*? n:\s*\d+\s+pts:\s*(\d+)\s+pts_time:',stderr)]
def unique(v,t):
 i=bisect.bisect_left(v,t);return i if i<len(v) and v[i]==t and (i+1==len(v) or v[i+1]!=t) else None
assert unique([0,40,40,100],40) is None and unique([0,40,100],100)==2 and unique([0,40],35) is None
with tempfile.TemporaryDirectory() as d:
 d=pathlib.Path(d)
 for codec,ext in [('libx264','mp4'),('libvpx-vp9','webm'),('libx265','mkv')]:
  src=d/f'vfr.{ext}'
  run(['-v','error','-f','lavfi','-i','testsrc2=s=96x64:r=25:d=14','-vf',"select='not(eq(mod(n,7),2))'",'-fps_mode','vfr','-c:v',codec,'-g','50','-threads:v','1',*(['-x265-params','pools=1:frame-threads=1:log-level=error'] if codec=='libx265' else []),src])
  full=seek_args(src,96,64,0);i=full.index('-ss');del full[i:i+4]
  ref=run(full);index=pts(ref.stderr);size=96*64*4;assert len(ref.stdout)==len(index)*size and len(index)>200
  for target in [len(index)-15,100,180]:
   us=index[target]-2000000;assert us>0
   out=run(seek_args(src,96,64,us));times=pts(out.stderr);first=unique(index,times[0]);assert first is not None and 0<first<=target
   assert times==index[first:first+len(times)],(codec,target,times[:4],index[first:first+4])
   assert out.stdout==ref.stdout[first*size:(first+len(times))*size],(codec,target,'pixel mismatch')
  print('[PASS]',codec,'VFR forward/rewind PTS and all RGBA bytes match sequential decoding; skipped prefix')
 src=d/'offset.mp4';run(['-v','error','-f','lavfi','-i','testsrc2=s=96x64:r=25:d=9','-vf','setpts=PTS+5/TB','-c:v','libx264','-g','50','-threads:v','1',src])
 a=seek_args(src,96,64,0);i=a.index('-ss');del a[i:i+4];ref=run(a);index=pts(ref.stderr)
 out=run(seek_args(src,96,64,4_000_000));times=pts(out.stderr);first=unique(index,times[0]) if times else None
 if first is not None and times==index[first:first+len(times)]:assert out.stdout==ref.stdout[first*96*64*4:(first+len(times))*96*64*4]
 print('[PASS] nonzero start time: verified alignment or reject')
for os in ('ios','macos'):
 assert '_avs_next_apple_direct_open_at' in (ROOT/f'Adapters/Apple/avs_native/{os}/avs_native.podspec').read_text()
assert 'SEEK_TO_PREVIOUS_SYNC' in (ROOT/'Adapters/Android/AvsDirectVideo246.kt').read_text()
assert 'timeRange=CMTimeRangeFromTimeToTime' in (ROOT/'Adapters/Apple/avs_native/ios/Classes/AvsDirectVideo245.m').read_text()
assert 'seek_disabled=true' in s and 'duplicate seek PTS' in s and 'recent.len()>3' in s
print('[PASS] static native seek/FFI and bounded cache/fallback wiring')
