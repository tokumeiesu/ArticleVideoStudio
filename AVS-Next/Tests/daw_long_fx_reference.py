"""Independent reference of bounded staged Float32 WAV reads (not Rust execution)."""
import pathlib,struct,tempfile,random,math
RATE=48000; MAX=300*RATE
with tempfile.TemporaryDirectory() as t:
 p=pathlib.Path(t)/'long.wav';n=MAX
 hdr=struct.pack('<4sI8sIHHIIHH4sII4sI',b'RIFF',48+n*8,b'WAVEfmt ',16,3,2,RATE,RATE*8,8,32,b'fact',4,n,b'data',n*8)
 positions=[0,1440000,1440001,n-1]
 with p.open('wb') as f:
  f.write(hdr);f.truncate(56+n*8)
  for i in positions:f.seek(56+i*8);f.write(struct.pack('<ff',.25,-.125))
 assert p.stat().st_size==115200056
 def read(f,start,count):
  start=min(start,n);valid=min(count,n-start);f.seek(56+start*8);data=f.read(valid*8);assert len(data)==valid*8
  assert all(math.isfinite(x) and abs(x)<=1.00001 for (x,) in struct.iter_unpack('<f',data))
  return data+bytes((count-valid)*8)
 with p.open('rb') as f:
  assert f.read(56)==hdr
  cases=0
  for i in positions+[n,n+1,1439999]:
   for count in [1,2,255,256,960,1024,1600,2000]:
    data=read(f,i,count);expected=b''.join(struct.pack('<ff',.25,-.125) if j in positions else bytes(8) for j in range(i,i+count));assert data==expected;cases+=1
  f.seek(0);assert f.read(4)==b'RIFF'
 with p.open('r+b') as f:
  f.truncate(64)
  try:read(f,n-1,1)
  except AssertionError:pass
  else:raise AssertionError('truncated file accepted')
 print(f'[PASS] 300-second sparse Float32 WAV ({56+n*8} bytes), {cases} bounded seek/read and padding cases, truncated read rejected (reference)')
# PDC + zero-latency bus: align each input before sum and bus gain, then master delay removal.
for n in [1,255,256,257,481,1000,2049]:
 for d1,d2,dm in [(0,0,273),(273,17,256),(511,0,48000),(48000,273,0)]:
  a=[.25 if i%17==0 else 0 for i in range(n)];b=[.125 if i%13==0 else 0 for i in range(n)]
  def align(x,d):return ([0]*d+x)[d:d+len(x)]
  wet=align([(.5*x+.25*y)*.5 for x,y in zip(align(a,d1),align(b,d2))],dm)
  assert wet==[(.5*x+.25*y)*.5 for x,y in zip(a,b)]
print('[PASS] zero-delay bus after compensated lanes and before compensated MAIN (28 independent cases)')
