"""Actual FFmpeg negative hardware probe + CPU replay; no GPU/native AVS build."""
from pathlib import Path
import re, subprocess, tempfile, random
from collections import OrderedDict
ROOT=Path(__file__).resolve().parents[1]
s=(ROOT/'Core/avs_core/src/direct_video.rs').read_text()
seek=s.split('if let Some(us)=seek{cmd.args([',1)[1].split(']).stdin',1)[0]
pre,post=seek.split(']).arg(path).args([',1)
def args(path,us):
 return [x.replace('{}.{:06}',f'{us//1000000}.{us%1000000:06}').replace('{w}','96').replace('{h}','64') for x in re.findall(r'"([^"\n]*)"',pre)+[str(path)]+re.findall(r'"([^"\n]*)"',post)]
def run(a,check=True):return subprocess.run(['ffmpeg','-hide_banner',*map(str,a)],capture_output=True,timeout=30,check=check)
def timestamps(stderr):return [int(x) for x in re.findall(rb'Parsed_showinfo_.*? n:\s*\d+\s+pts:\s*(\d+)\s+pts_time:',stderr)]
with tempfile.TemporaryDirectory() as t:
 p=Path(t)/'vfr.mp4';run(['-v','error','-f','lavfi','-i','testsrc2=s=96x64:r=25:d=8','-vf',"select='not(eq(mod(n,7),2))'",'-fps_mode','vfr','-c:v','libx264','-g','25','-threads:v','1',p])
 full=run(args(p,0));assert len(full.stdout)==len(timestamps(full.stderr))*96*64*4
 for start in [0,3_000_000]:
  bad=run(['-hwaccel','avs-invalid-device',*args(p,start)],False);assert bad.returncode!=0 and not bad.stdout
  expected=run(args(p,start));retry=run(args(p,start));assert retry.stdout==expected.stdout and timestamps(retry.stderr)==timestamps(expected.stderr)
 print('[PASS] actual FFmpeg rejected hardware mode, CPU retry from zero and seek: PTS and RGBA byte equality')
 hw=(ROOT/'Core/avs_core/src/video_hardware.rs').read_text();assert all(x in hw for x in ['"cuda"','"d3d11va"','"vaapi"','"videotoolbox"','"-hwaccel_output_format"','"nv12"','AVS_GPU_DECODE'])
 assert 'state.hardware_index+=1;continue' in s and 'state.session=None;' in s and 'let seek=seek.or_else(||hardware.map(|_|0))' in s
 pipe=(ROOT/'Core/avs_core/src/mp4_pipe.rs').read_text();assert 'cmd.arg("-vaapi_device").arg(node)' in pipe and 'cmd.args(["-vf","format=nv12,hwupload"])' in pipe
 assert "['vaapi','nvenc','qsv','amf']" in (ROOT/'Adapters/Linux/native_library.dart').read_text()
 for codec in ['h264_vaapi','hevc_vaapi']:
  output=Path(t)/(codec+'.mp4');bad=run(['-v','error','-vaapi_device','/avs-missing-render-device','-f','lavfi','-i','testsrc2=s=96x64:r=25:d=0.4','-vf','format=nv12,hwupload','-c:v',codec,output],False);assert bad.returncode!=0 and not output.exists()
 print('[PASS] actual FFmpeg invalid VAAPI device rejected for H.264 and HEVC; static GPU upload / CPU fallback wiring')
 print('[SKIP] physical GPU decode/encode: not verified')
opus=(ROOT/'Core/avs_core/src/opus_audio.rs').read_text();limit=int(re.search(r'RECENT_PAGES:usize=(\d+)',opus)[1]);page=65536
cache=OrderedDict();hits=misses=0
def data(i):return random.Random(i).randbytes(page)
for i in [*range(limit),0,1,2,limit,3,*range(4,limit+1),1,limit+1]:
 if i in cache:got=cache.pop(i);hits+=1
 else:
  got=data(i);misses+=1
  if len(cache)==limit:cache.popitem(last=False)
 cache[i]=got;assert got==data(i) and len(cache)<=limit
assert hits>0 and misses>limit
print(f'[PASS] independent Opus LRU model: {limit} pages, {hits} hits, {misses} misses, exact bytes')
