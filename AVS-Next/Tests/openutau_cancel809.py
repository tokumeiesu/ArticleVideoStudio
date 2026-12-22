"""Real OS cache locks and isolated cancellation/atomic-singer tests."""
from pathlib import Path
import runpy,subprocess,sys,tempfile,time,unittest

P=Path(__file__).resolve().parents[1]/'Flutter/assets/daw_runtime'
W=runpy.run_path(str(P/'MidiR129a/openutau.py'))

def state_marker(root,name):
 return root/name

class StopWhen:
 def __init__(self,fn):self.fn=fn
 def exists(self):return self.fn()

class Cancel809(unittest.TestCase):
 def test_real_another_process_keeps_its_cache_lock(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);args=[sys.executable,'-B',__file__]
   holder=subprocess.Popen(args+['hold',d],stdin=subprocess.DEVNULL)
   contender=None
   try:
    limit=time.monotonic()+8
    while not (root/'held').exists():
     self.assertIsNone(holder.poll());self.assertLess(time.monotonic(),limit);time.sleep(.03)
    contender=subprocess.Popen(args+['wait',d],stdin=subprocess.DEVNULL)
    while not (root/'waiting').exists():
     self.assertIsNone(contender.poll());self.assertLess(time.monotonic(),limit);time.sleep(.03)
    start=time.monotonic();(root/'cancel').touch()
    self.assertEqual(contender.wait(timeout=5),0)
    self.assertLess(time.monotonic()-start,5)
    self.assertIsNone(holder.poll());self.assertFalse((root/'acquired').exists())
   finally:
    (root/'release').touch()
    try:holder.wait(timeout=5)
    except subprocess.TimeoutExpired:holder.kill();holder.wait()
    if contender is not None and contender.poll() is None:contender.kill();contender.wait()
   with W['lock373'](root/'session.lock'):pass
 def test_cancelled_staging_never_publishes_and_warm_cache_survives(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);bundle=root/'bundle';cache=root/'cache'
   (bundle/'host').mkdir(parents=True);(bundle/'voicebanks'/'sample').mkdir(parents=True)
   (bundle/'host'/'test.bin').write_bytes(b'fixture')
   (bundle/'voicebanks'/'sample'/'a.wav').write_bytes(b'a'*32768)
   (bundle/'voicebanks'/'sample'/'b.wav').write_bytes(b'b'*32768)
   sha=W['seal'](bundle);data=cache/sha/'data';inventory=cache/sha/'singers.json'
   predicate=StopWhen(lambda:(data/'Singers/sample/a.wav').exists() and not inventory.exists())
   with self.assertRaises(InterruptedError):
    with W['song_session373'](bundle,sha,cache,cancel_file=predicate):self.fail('cancelled setup cannot provide session')
   self.assertFalse(inventory.exists());self.assertFalse(data.exists())
   with W['song_session373'](bundle,sha,cache):pass
   old=inventory.read_bytes();known=(data/'Singers/sample/a.wav').read_bytes()
   with self.assertRaises(InterruptedError):
    with W['song_session373'](bundle,sha,cache,cancel_file=StopWhen(lambda:True)):self.fail('cancelled reuse cannot provide session')
   self.assertEqual(inventory.read_bytes(),old)
   self.assertEqual((data/'Singers/sample/a.wav').read_bytes(),known)
 def test_hash_remains_verified_and_cancellable_per_block(self):
  with tempfile.TemporaryDirectory() as d:
   p=Path(d)/'native.bin';p.write_bytes(b'x'*(3*1024*1024))
   count=iter([False,True])
   with self.assertRaises(InterruptedError):W['hashfile'](p,StopWhen(lambda:next(count)))
   self.assertEqual(W['hashfile'](p),__import__('hashlib').sha256(p.read_bytes()).hexdigest())
if __name__=='__main__':
 if len(sys.argv)==3:
  mode,root=sys.argv[1:];root=Path(root)
  if mode=='hold':
   with W['lock373'](root/'session.lock'):
    (root/'held').touch()
    limit=time.monotonic()+15
    while not (root/'release').exists():
     if time.monotonic()>limit:sys.exit(2)
     time.sleep(.03)
  elif mode=='wait':
   (root/'waiting').touch()
   try:
    with W['lock373'](root/'session.lock',root/'cancel'):(root/'acquired').touch()
   except InterruptedError:sys.exit(0)
   sys.exit(1)
  else:sys.exit(2)
 else:unittest.main(verbosity=2)
