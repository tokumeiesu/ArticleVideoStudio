"""Real Python worker/DSP with synthetic PCM, no model inference claim."""
from pathlib import Path
import contextlib, io, json, math, runpy, struct, threading, unittest, wave
from unittest.mock import patch
R=Path(__file__).resolve().parents[1]
A=runpy.run_path(str(R/'Flutter/assets/environment/aivis_run.py'))
D=runpy.run_path(str(R/'Flutter/assets/embedded_python/aivis_score296.py'))
W=runpy.run_path(str(R/'Flutter/assets/environment/voice_worker.py'))
def tone(n=12000):
 b=io.BytesIO()
 with wave.open(b,'wb') as f:f.setparams((1,2,24000,0,'NONE',''));f.writeframes(b''.join(struct.pack('<h',round(9000*math.sin(2*math.pi*220*i/24000))) for i in range(n)))
 return b.getvalue()
def batch():return dict(mode='score_batch604',style=7,ticks=1800,notes=[dict(start=i*600,length=480,midi=69 if i!=1 else 72,intensity=80,text='あ' if i!=1 else 'い') for i in range(3)])
class Vocal604(unittest.TestCase):
 def test_schema(self):
  self.assertEqual(A['request'](json.dumps(batch())),batch())
  for k,v in [('start',-1),('length',38),('midi',97),('text',''),('intensity',True)]:
   b=batch();b['notes'][1][k]=v
   with self.assertRaises(ValueError):A['request'](json.dumps(b))
 def test_pipeline_overlap_and_cache(self):
  raw=tone();calls=[];next_started=threading.Event();allow_next=threading.Event();published=[];dsp_calls=[]
  def call(path,*args,**kwargs):
   if path.startswith('/audio_query'):
    calls.append(path)
    if len(calls)==2:next_started.set();assert allow_next.wait(5)
    return b'{}'
   return raw
  def dsp(source,midi,intensity,frames,check):
   dsp_calls.append(midi)
   if len(dsp_calls)==1:assert next_started.wait(5),'next inference must overlap first DSP';allow_next.set()
   return D['note_wave'](source,midi,intensity,frames,check)
  pcm=A['score_batch604'](batch(),call,A['ScoreSources'](),{'note_wave':dsp},lambda:None,lambda i,p:published.append((i,p)))
  self.assertEqual(len(calls),2);self.assertEqual(dsp_calls,[69,72]);self.assertEqual([i for i,p in published],[0,1,2]);self.assertEqual(published[0][1],published[2][1]);self.assertEqual(len(pcm),44+1800*50);self.assertEqual(pcm[44+480*50:44+600*50],bytes(120*50))
 def test_gpu_probe_fallback(self):
  fn=A['score_session604'];g=fn.__wrapped__.__globals__;calls=[]
  @contextlib.contextmanager
  def managed(*args,**kwargs):
   gpu=kwargs.get('use_gpu',False);calls.append(('start',gpu))
   try:
    if gpu:raise RuntimeError('GPU missing')
    yield [],lambda *a,**k:None
   finally:calls.append(('close',gpu))
  with patch.dict(g,{'gpu_candidate604':lambda _:True}),patch.dict(g['A'],{'managed_session':managed}):
   with fn(None,None,threading.Event(),'win-x64',batch(),A['ScoreSources']()):calls.append(('active',False))
  self.assertEqual(calls,[('start',True),('close',True),('start',False),('active',False),('close',False)])
 def test_edge_fade_matches_old(self):
  import array,random
  rng=random.Random(604)
  for n in (1,2,3,239,240,241,12000):
   a=array.array('h',[rng.randint(-32768,32767) for _ in range(n)]);data=a.tobytes();ramp=min(120,n//2)
   if ramp:
    for i in range(n):a[i]=round(a[i]*min(1,(i+1)/ramp,(n-i)/ramp))
   self.assertEqual(W['score_piece'](data,n,n),a.tobytes())
if __name__=='__main__':unittest.main(verbosity=2)
