"""Actual shared bundled DSP tests; synthetic PCM, not real AIVMX inference."""
import io,json,math,pathlib,runpy,shlex,struct,subprocess,sys,tempfile,unittest,wave
ROOT=pathlib.Path(__file__).resolve().parents[1];SRC=ROOT/'Flutter/assets/embedded_python/aivis_score296.py';D=runpy.run_path(str(SRC))

def tone(rate=24000,hz=220,seconds=.5,ch=1,amp=9000):
 b=io.BytesIO()
 with wave.open(b,'wb') as f:
  f.setparams((ch,2,rate,0,'NONE',''));f.writeframes(b''.join(struct.pack('<h',round(amp*math.sin(2*math.pi*hz*i/rate)))*ch for i in range(round(rate*seconds))))
 return b.getvalue()

def check_pitch(data,midi,frames=12000):
 with wave.open(io.BytesIO(data),'rb') as f:
  assert (f.getnchannels(),f.getsampwidth(),f.getframerate(),f.getnframes())==(1,2,24000,frames);x=struct.unpack('<%dh'%frames,f.readframes(frames))
 hz=sum(x[i-1]<=0<x[i] for i in range(1000,frames-1000))*24000/(frames-2000)
 assert abs(hz-440*2**((midi-69)/12))<12,(midi,hz)
 return x

class Score(unittest.TestCase):
 def test_pitch_rates(self):
  for rate in (24000,44100,48000):
   for midi in (57,60,69,72):
    with self.subTest(rate=rate,midi=midi):
     wav,measured=D['note_wave'](tone(rate),midi,80,12000);self.assertAlmostEqual(measured,57,places=1);check_pitch(wav,midi)
 def test_stereo_duration_and_velocity(self):
  src=tone(48000,ch=2);a,_=D['note_wave'](src,69,100,18000);b,_=D['note_wave'](src,69,50,18000)
  x=check_pitch(a,69,18000);y=check_pitch(b,69,18000);self.assertLess(abs(x[0]),100);self.assertLess(abs(x[-1]),100);self.assertLessEqual(abs(max(x)/2-max(y)),1)
 def test_unvoiced_and_silence(self):
  # Short source lacks sufficient correlation windows, preserving original pitch.
  _,measured=D['note_wave'](tone(seconds=.04),69,80,1200);self.assertIsNone(measured)
  with self.assertRaisesRegex(ValueError,'silent note'):D['note_wave'](tone(amp=0),69,80,12000)
 def test_invalid_source_and_note(self):
  for wav in (b'',tone()[:-2],tone(rate=8000),tone(seconds=12.01)):
   with self.assertRaises(ValueError):D['note_wave'](wav,69,80,12000)
  for midi,intensity,frames in ((True,80,12000),(97,80,12000),(69,0,12000),(69,80,240001)):
   with self.assertRaises(ValueError):D['note_wave'](tone(),midi,intensity,frames)
 def test_cancellation(self):
  calls=[]
  def stop():
   calls.append(1)
   if len(calls)>3:raise InterruptedError('cancel')
  with self.assertRaises(InterruptedError):D['note_wave'](tone(),69,80,12000,stop)
 def test_dispatch_exclusive_output(self):
  with tempfile.TemporaryDirectory(prefix='avs-aivis-note-') as td:
   p=pathlib.Path(td);(p/'source.wav').write_bytes(tone());req=json.dumps(dict(op='aivis_score_note',directory=td,midi=69,intensity=80,frames=12000))
   self.assertTrue(json.loads(D['dispatch'](req))['ok']);check_pitch((p/'note.wav').read_bytes(),69);self.assertFalse(json.loads(D['dispatch'](req))['ok'])
   (p/'note.wav').unlink();(p/'source.wav').unlink();(p/'source.wav').symlink_to('/etc/passwd');self.assertFalse(json.loads(D['dispatch'](req))['ok']);self.assertFalse((p/'note.wav').exists())
 def test_ipc_schema(self):
  f=runpy.run_path(str(ROOT/'Flutter/assets/environment/aivis_run.py'))['request'];req=dict(mode='score_note',style=7,text='あ',speed=1,volume=1,midi=69,intensity=80,frames=12000)
  self.assertEqual(f(json.dumps(req)),req)
  for changes in ({'midi':True},{'frames':974},{'speed':.5},{'endpoint':'http://example.org'},{'style':True}):
   with self.assertRaises(ValueError):f(json.dumps(dict(req,**changes)))
 def test_both_actual_cpython_bridges(self):
  harness=(ROOT/'Tests/environment280_aivis_hub.py').read_text().split("write_text(r'''",1)[1].split("'''",1)[0]
  with tempfile.TemporaryDirectory(prefix='avs-aivis-note-') as td:
   t=pathlib.Path(td);(t/'harness.c').write_text(harness);(t/'source.wav').write_bytes(tone(44100));req=t/'req.json';req.write_text(json.dumps(dict(op='aivis_score_note',directory=td,midi=69,intensity=80,frames=12000)))
   flags=shlex.split(subprocess.check_output(['python3-config','--embed','--cflags','--ldflags'],text=True));home=subprocess.check_output(['python3-config','--prefix'],text=True).strip();minor=f'{sys.version_info.major}.{sys.version_info.minor}'
   for bridge,defines in [('Core/embedded_python/bridge.c',['-DAVS_PRIVATE_HOME']),('Adapters/iOS/ApplePythonBridge264.c',['-pthread'])]:
    exe=t/pathlib.Path(bridge).stem;subprocess.run(['cc',*defines,'-DAVS_PY_MINOR="'+minor+'"',str(ROOT/bridge),str(t/'harness.c'),'-o',str(exe),*flags],check=True)
    reply=json.loads(subprocess.check_output([str(exe),home,str(SRC),str(req)],text=True,timeout=30));self.assertTrue(reply['ok'],reply);check_pitch((t/'note.wav').read_bytes(),69);(t/'note.wav').unlink()
 def test_wiring(self):
  lib=ROOT/'Flutter/lib';s=(lib/'aivis_score296.dart').read_text();self.assertIn("_desktop.execute('score_note'",s);self.assertIn('()=>runBundledAivisScore',s);self.assertIn('inferenceMemory.run',s);self.assertIn('renderVoiceScorePieces(score',s);self.assertIn('verifyVoiceScoreWave(score,out)',(lib/'voice_score295.dart').read_text());self.assertIn('await dir.delete(recursive:true)',s)
  d=(lib/'daw_runtime.dart').read_text();self.assertIn('await catalogue.close()',d);self.assertIn('await client.close()',d);self.assertIn('await _publish(context,s,start,revision,file.path,dest',d);self.assertIn('setupBundledAivisAcoustic(context)',d);self.assertIn('setupAivisRuntime(context)',d)
  self.assertIn('setupDawAivisScore(context)',(lib/'environment_setup.dart').read_text());self.assertIn('VocalQueue586',(lib/'midi_docks.dart').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
