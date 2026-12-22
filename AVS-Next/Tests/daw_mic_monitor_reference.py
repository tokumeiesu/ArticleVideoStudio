"""Independent PCM16 capture and monitor reference; not Dart execution."""
import io, random, struct, wave
rng=random.Random(225)
raw=struct.pack('<4097h',*[-32768,32767,0]+[rng.randint(-32768,32767) for _ in range(4094)])
for limit in (1,2,17,4096,4097,5000):
 for chunk in (1,2,3,7,64,255,1024,8193):
  carry=b''; saved=bytearray(); dropped=0; submitted=1024; consumed=0
  for i in range(0,len(raw),chunk):
   if len(saved)==limit*2:break
   data=carry+raw[i:i+chunk]; even=len(data)//2*2
   accepted=data[:min(even,limit*2-len(saved))]; saved.extend(accepted)
   carry=data[even:] if len(saved)<limit*2 else b''
   # Device consumption may lag; the monitor must not modify capture.
   consumed=min(submitted,consumed+rng.randrange(1025)); frames=len(accepted)//2
   count=min(frames,4096-(submitted-consumed)); dropped+=frames-count; submitted+=count
   assert 0<=submitted-consumed<=4096
   samples=struct.unpack('<'+'h'*frames,accepted)
   monitor=[x/32768*.25 for x in samples[frames-count:] for _ in range(2)]
   assert all(abs(x)<=.25 for x in monitor)
   assert all(monitor[j]==monitor[j+1] for j in range(0,len(monitor),2))
  assert not carry and bytes(saved)==raw[:limit*2]
  wav=io.BytesIO()
  with wave.open(wav,'wb') as w:w.setparams((1,2,48000,0,'NONE','not compressed'));w.writeframes(saved)
  with wave.open(io.BytesIO(wav.getvalue()),'rb') as r:
   assert (r.getnchannels(),r.getsampwidth(),r.getframerate())==(1,2,48000)
   assert r.readframes(r.getnframes())==saved
print('[PASS] microphone PCM reference: 48 chunk/cap schedules, WAV exact samples, independent monitor gain and bounded backlog')
