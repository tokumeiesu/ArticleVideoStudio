"""Score worker contract, using a fake synthesizer; no actual model claim."""
import copy, hashlib, importlib.util, io, json, math, sys, tempfile, types, unittest, wave
from pathlib import Path
from unittest.mock import patch
spec=importlib.util.spec_from_file_location('voice_worker',Path(__file__).resolve().parents[1]/'Flutter/assets/environment/voice_worker.py')
w=importlib.util.module_from_spec(spec);spec.loader.exec_module(w)
def request():
    return dict(schema=2,lines=[dict(styleId=1,text='あ'),dict(styleId=1,text='い')],speed=1,pitch=0,intonation=1,volume=1,gapMs=0,notes=[dict(start=96,length=480,midi=69,intensity=80),dict(start=672,length=240,midi=72,intensity=100)],scoreTicks=960)
def query():
    return types.SimpleNamespace(accent_phrases=[types.SimpleNamespace(moras=[types.SimpleNamespace(consonant_length=.03,vowel_length=.17,pitch=5.0),types.SimpleNamespace(consonant_length=None,vowel_length=.1,pitch=0)],pause_mora=None)])
class Test(unittest.TestCase):
    def test_reject(self):
        for key,value in [('start',500),('length',38),('midi',97),('intensity',0)]:
            d=request();d['notes'][1][key]=value
            with self.assertRaises(ValueError):w.request(d)
        d=request();del d['scoreTicks']
        with self.assertRaises(ValueError):w.request(d)
        d=request();d['schema']=1;del d['scoreTicks'];del d['notes'];self.assertEqual(w.request(d),d)
    def test_note_query(self):
        q=query();w.note_query(q,request()['notes'][0]);a,b=q.accent_phrases[0].moras
        self.assertAlmostEqual(a.pitch,math.log(440));self.assertEqual(b.pitch,0);self.assertAlmostEqual(a.consonant_length+a.vowel_length+b.vowel_length,.5);self.assertEqual(q.volume_scale,.8)
    def test_run(self):
        self.run_fixture(False)
    def test_progressive(self):
        self.run_fixture(True)
    def run_fixture(self,stream):
        calls=[]
        class Synth:
            def __init__(self,*a,**k):calls.append('session')
            def load_voice_model(self,m):calls.append('load')
            def create_audio_query(self,*a):return query()
            def synthesis(self,q,sid):
                ms=q.accent_phrases[0].moras
                if stream and len(calls)==3:
                    self.assert_note=(job/'note-0000.pcm').read_bytes()
                    if len(self.assert_note)!=480*25*2 or (job/'note-0001.pcm').exists() or (job/'dialogue.wav').exists():raise AssertionError('first note must be published before second synthesis')
                calls.append(ms[0].pitch)
                n=round(24000*sum((m.consonant_length or 0)+m.vowel_length for m in ms));b=io.BytesIO()
                with wave.open(b,'wb') as f:f.setparams((1,2,24000,0,'NONE',''));f.writeframes(b'\x10\x01'*n)
                return b.getvalue()
        class Model:
            metas=[types.SimpleNamespace(styles=[types.SimpleNamespace(id=1)])]
            def __enter__(self):return self
            def __exit__(self,*a):pass
        fake=types.ModuleType('voicevox_core.blocking');fake.Onnxruntime=types.SimpleNamespace(load_once=lambda **k:None);fake.OpenJtalk=lambda x:None;fake.Synthesizer=Synth;fake.VoiceModelFile=types.SimpleNamespace(open=lambda x:Model())
        parent=types.ModuleType('voicevox_core');parent.blocking=fake
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp);root=p/'voicevox';root.mkdir();m=root/'manifest.json';m.write_bytes(b'fixture');job=p/'job';job.mkdir();(job/'request.json').write_text(json.dumps(request()),encoding='utf-8')
            with patch.dict(sys.modules,{'voicevox_core':parent,'voicevox_core.blocking':fake}),patch.object(w,'manifest',return_value=(p,p,[(p,{1})],{1:('credit','license')})):
                w.run(p,job,hashlib.sha256(m.read_bytes()).hexdigest(),stream)
            result=json.loads((job/'result.json').read_text());self.assertEqual(result['samples'],24000);self.assertEqual([(c['startSample'],c['endSample']) for c in result['cues']],[(2400,14400),(16800,22800)])
            with wave.open(str(job/'dialogue.wav'),'rb') as f:data=f.readframes(f.getnframes())
            if stream:
                self.assertEqual((job/'note-0000.pcm').read_bytes(),data[2400*2:14400*2]);self.assertEqual((job/'note-0001.pcm').read_bytes(),data[16800*2:22800*2]);self.assertFalse(list(job.glob('*.pcm.tmp')))
            else:self.assertFalse(list(job.glob('note-*.pcm')))
            for a,b in [(0,2400),(14400,16800),(22800,24000)]:self.assertEqual(data[2*a:2*b],b'\0'*(2*(b-a)))
            self.assertEqual(calls[:2],['session','load']);self.assertEqual(len(calls),4);self.assertAlmostEqual(calls[2],math.log(440));self.assertAlmostEqual(calls[3],math.log(440*2**.25))
class Wiring(unittest.TestCase):
    def test_legacy_functions_identical(self):
        import ast
        root=Path(__file__).resolve().parents[1]
        old=root.parent/'Source/Common/AvsBundledWorkersR141ifix5/PythonVoiceR117/worker.py'
        if not old.exists():self.skipTest('optional Foundation reference not bundled')
        def bodies(p):return {n.name:ast.dump(n,include_attributes=False) for n in ast.parse(p.read_text()).body if isinstance(n,ast.FunctionDef) and n.name in ('note_query','score_piece','run')}
        self.assertEqual(bodies(old),bodies(root/'Flutter/assets/environment/voice_worker.py'))
    def test_shared_execution_wiring(self):
        root=Path(__file__).resolve().parents[1]/'Flutter/lib'
        s=(root/'environment_voice_execution.dart').read_text();self.assertIn("'schema':2",s);self.assertIn('renderBundledVoiceScore(score,style,_bundled,progress,onNote604:onNote604)',s);self.assertIn('verifyVoiceScoreWave(score,wav)',s);self.assertIn('inferenceMemory.runModel(InferenceWork.speech,bytes',s)
        m=(root/'bundled_voice.dart').read_text();self.assertIn('tuneVoiceScoreQuery(data,note)',m);self.assertIn('fitVoiceScoreNote(wav,command.length*25)',m);self.assertIn('finally{_busy=false;}',m)
        d=(root/'daw_runtime.dart').read_text();self.assertIn('await voice.renderScore(plan,selection.$2',d);self.assertIn('check:check);committed=true',d);self.assertIn('onCancel:(){cancelled=true;voice.cancel();}',d);self.assertIn('setupSpeechRuntime(context,voicevoxEnvironment)',d)
        self.assertIn('dawVoiceScoreEnvironment:item(dawVoiceScoreEnvironment', (root/'environment_setup.dart').read_text())
        self.assertIn('VocalQueue586',(root/'midi_docks.dart').read_text())
    def test_legacy_note_duration_guard(self):
        with self.assertRaises(ValueError):w.score_piece(b'\x01\x00'*100,100,12000)
        piece=w.score_piece(b'\x00\x10'*12000,12000,12000);self.assertEqual(len(piece),24000);self.assertLess(int.from_bytes(piece[:2],'little',signed=True),4096);self.assertEqual(int.from_bytes(piece[1000:1002],'little',signed=True),4096)
if __name__=='__main__':unittest.main(verbosity=2)
