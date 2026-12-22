"""Actual single-file hybrid writer: decode before and after in-place finalization."""
import pathlib,subprocess,tempfile,unittest,shutil,importlib.util
R=pathlib.Path(__file__).resolve().parents[1]
def run(*args):return subprocess.check_output([str(a) for a in args],stderr=subprocess.PIPE,timeout=90)
def tags(p):
 b=p.read_bytes();i=13
 while i<len(b):
  t=b[i];n=int.from_bytes(b[i+1:i+4],'big');ts=int.from_bytes(b[i+4:i+7],'big')+(b[i+7]<<24);d=b[i+11:i+11+n];i+=15+n;yield t,ts,d
 assert i==len(b)
def annex_config(c):
 p=23;out=b''
 for _ in range(c[22]):
  t=c[p]&63;n=int.from_bytes(c[p+1:p+3],'big');p+=3
  for _ in range(n):
   z=int.from_bytes(c[p:p+2],'big');p+=2
   if t in (32,33,34):out+=b'\0\0\0\1'+c[p:p+z]
   p+=z
 return out
def annex_sample(d):
 p=0;out=b''
 while p<len(d):
  n=int.from_bytes(d[p:p+4],'big');p+=4;assert n>=2 and p+n<=len(d);out+=b'\0\0\0\1'+d[p:p+n];p+=n
 return out
def hashes(p,stream):
 return [x.split(',')[-1].strip() for x in run('ffmpeg','-v','error','-i',p,'-map',stream,'-f','framemd5','-').decode().splitlines() if not x.startswith('#')]
class Hybrid(unittest.TestCase):
 @unittest.skipUnless(all(shutil.which(x) for x in ['kotlinc','java','ffmpeg']),'tools missing')
 def test_actual(self):
  with tempfile.TemporaryDirectory() as tmp:
   root=pathlib.Path(tmp);jar=root/'test.jar'
   run('kotlinc',R/'Adapters/Android/AvsEncodedJournal359.kt',R/'Adapters/Android/AvsEnhancedFlv360.kt',R/'Adapters/Android/AvsHybridMp4364.kt',R/'Tests/AndroidHybridMp4364Test.kt','-include-runtime','-d',jar)
   for codec,opts in [('hevc',['-c:v','libx265','-x265-params','bframes=0:pools=1:frame-threads=1:keyint=30','-preset','ultrafast']),('av01',['-c:v','libaom-av1','-cpu-used','8','-lag-in-frames','0','-g','30'])]:
    fixture=root/(codec+'.flv');run('ffmpeg','-v','error','-f','lavfi','-i','testsrc2=size=160x96:rate=30:duration=2','-f','lavfi','-i','sine=frequency=440:sample_rate=48000:duration=2',*opts,'-pix_fmt','yuv420p','-threads','2','-c:a','aac','-ac','2','-f','flv',fixture)
    for variant in (['annex','hvcc'] if codec=='hevc' else ['av1c','obu']):
     d=root/variant;d.mkdir();lines=[]
     for t,ts,payload in tags(fixture):
      if t==9:
       mode=payload[0]&15
       if mode==0:(d/'video.csd').write_bytes(annex_config(payload[5:]) if variant=='annex' else payload[9:] if variant=='obu' else payload[5:]);continue
       if mode not in (1,3):continue
       key=int((payload[0]>>4)&7==1);data=payload[5:]
       if codec=='hevc' and mode==1:assert data[:3]==b'\0\0\0';data=data[3:]
       if variant=='annex':data=annex_sample(data)
       track=0
      elif t==8:
       if payload[1]==0:(d/'audio.csd').write_bytes(payload[2:]);continue
       assert payload[1]==1;data=payload[2:];track=1;key=1
      else:continue
      name=f'p{len(lines)}';(d/name).write_bytes(data);lines.append(f'{track} {ts*1000} {key} {name}')
     (d/'packets.txt').write_text('\n'.join(lines)+'\n');print(run('java','-jar',jar,d,'video/'+codec).decode().strip())
     for stream in ('0:v:0','0:a:0'):
      for target in ('fragmented.mp4','test.mp4'):self.assertEqual(hashes(fixture,stream),hashes(d/target,stream))
     def boxes(path):
      b=path.read_bytes();i=0;out=[]
      while i<len(b):
       n=int.from_bytes(b[i:i+4],'big');t=b[i+4:i+8];n=int.from_bytes(b[i+8:i+16],'big') if n==1 else n;assert 8<=n<=len(b)-i;out.append(t);i+=n
      return out
     self.assertIn(b'moof',boxes(d/'fragmented.mp4'));self.assertEqual(boxes(d/'test.mp4'),[b'ftyp',b'mdat',b'moov'])
     (d/'test.mp4').unlink();run('java','-jar',jar,d,'video/'+codec,'crash')
     for stream in ('0:v:0','0:a:0'):self.assertEqual(hashes(fixture,stream),hashes(d/'test.mp4',stream))
     self.assertIn(b'moof',boxes(d/'test.mp4'))
 def test_runner(self):
  spec=importlib.util.spec_from_file_location('a',R/'Adapters/Android/build_adapter.py');a=importlib.util.module_from_spec(spec);spec.loader.exec_module(a)
  with tempfile.TemporaryDirectory() as tmp:
   k=pathlib.Path(tmp)/'android/app/src/main/kotlin/com/avs/MainActivity.kt';k.parent.mkdir(parents=True);k.write_text('package com.avs\n\nclass MainActivity : FlutterActivity() {}\n');a.install_studio_adjacent(pathlib.Path(tmp));f=k.with_name('AvsHybridMp4364.kt');self.assertTrue(f.is_file());f.unlink();a.install_studio_adjacent(pathlib.Path(tmp));self.assertEqual(f.read_text(),'package com.avs\n'+(R/'Adapters/Android/AvsHybridMp4364.kt').read_text())
 def test_wiring(self):
  k=(R/'Adapters/Android/AvsLiveRecord358.kt').read_text();self.assertIn('if(file!=null&&!hybrid)',k);self.assertIn('if(hybrid)hybridMux=AvsHybridMp4364',k);self.assertIn('else journal=AvsEncodedJournal359.Writer',k);self.assertLess(k.index('hybridMux?.append(packet)'),k.index('publisher?.offer(packet)'));self.assertIn('hybridMux?.finish()',k);self.assertIn('hybridMux?.close()',k)
  for p,t in [('Flutter/lib/main.dart','androidHybrid:androidHybrid'),('Flutter/lib/live_recording.dart','hybrid:(android&&androidHybrid)||(ios&&iosHybrid&&destination!=null)'),('Flutter/lib/platform/android_live_recording.dart',"'hybrid':hybrid")]:self.assertIn(t,(R/p).read_text())
if __name__=='__main__':unittest.main(verbosity=2)
