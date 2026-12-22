"""Exercise the translated parser, SMF writer and actual Linux FD / subprocess lifecycle."""
import importlib.util, json, os, pathlib, struct, subprocess, sys, tempfile, time
worker=pathlib.Path(__file__).resolve().parents[1]/'Flutter/assets/daw_runtime/DawMidi/record.py'
spec=importlib.util.spec_from_file_location('record_worker',worker);m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
events=[];p=m.MidiStream(lambda *v:events.append(v))
for data in ([0x91,60,0xf8],[100,61,0,0xc1,2,3],[0xd1,20,30,0x81,60,64,0xf0,1,2],[0xf7,62,120,0x90,64,127]):p.feed(data)
assert events==[(1,60,100),(1,61,0),(1,60,0),(0,64,127)]
def decode(b):
 assert b[:14]==b'MThd'+struct.pack('>IHHH',6,0,1,480) and b[14:18]==b'MTrk' and struct.unpack('>I',b[18:22])[0]==len(b)-22
 pos=22;t=0;out=[]
 def vlq():
  nonlocal pos
  v=0
  while True:
   x=b[pos];pos+=1;v=v*128+(x&127)
   if x<128:return v
 while pos<len(b):
  t+=vlq();st=b[pos];pos+=1
  if st==255:
   ty=b[pos];pos+=1;n=vlq();data=b[pos:pos+n];pos+=n
   if ty==47:assert pos==len(b);break
   assert ty==81 and n==3
  else:
   assert st&240 in (128,144);out.append((t,st,b[pos],b[pos+1]));pos+=2
 return out,t
x=m.Take(120);x.note(0,60,100,0);x.note(0,64,80,250_000_000);x.note(0,60,0,500_000_000);x.note(0,64,90,500_000_000);x.note(0,64,0,500_000_000)
assert decode(x.finish(750_000_000))==([(0,144,60,100),(240,144,64,80),(480,128,60,0),(480,128,64,0),(480,144,64,90),(481,128,64,0)],720)
x=m.Take(60);x.note(9,36,100,0);assert decode(x.finish(1_000_000_000))[0]==[(0,153,36,100),(480,137,36,0)]
try:m.Take(120).finish(100)
except ValueError:pass
else:raise AssertionError('empty take')
if sys.platform.startswith('linux'):
 with tempfile.TemporaryDirectory() as tmp:
  fifo=pathlib.Path(tmp)/'midi';os.mkfifo(fifo);fd=os.open(fifo,os.O_RDWR|os.O_NONBLOCK)
  path=pathlib.Path(tmp)/'take.mid'
  # Test-only device discovery injection; production worker has no arbitrary-device override.
  script='import runpy,sys; m=runpy.run_path(sys.argv[1]); f=m["record"]; f.__globals__["devices"]=lambda:[{"id":sys.argv[2]}]; f(sys.argv[2],120,sys.argv[3],True)'
  try:
   for cmd in ('stop','cancel'):
    proc=subprocess.Popen([sys.executable,'-B','-c',script,str(worker),str(fifo),str(path)],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
    try:
     ready=json.loads(proc.stdout.readline());assert ready['ready'] and isinstance(ready['elapsed_us'],int) and 0<=ready['elapsed_us']<=120_000_000;os.write(fd,bytes([0x90,60,100,64,90]));time.sleep(.04);os.write(fd,bytes([0x80,60,0]));time.sleep(.02)
     out,err=proc.communicate(cmd+'\n',timeout=5);assert proc.returncode==0,err
     reports=[json.loads(line) for line in out.splitlines()]
     assert [event for r in reports for event in r.get('monitor',[])]==[[0,60,100],[0,64,90],[0,60,0]]
     if cmd=='stop':
      assert reports[-1]['notes']==2;ev,end=decode(path.read_bytes());assert len(ev)==4 and {e[2] for e in ev}=={60,64} and end>0;path.unlink()
     else:assert not path.exists()
    finally:
     if proc.poll() is None:proc.kill();proc.wait()
  finally:os.close(fd)
print('MIDI parser, timing, retrigger, held notes, SMF, empty take, Linux FD + stop/cancel verified')
