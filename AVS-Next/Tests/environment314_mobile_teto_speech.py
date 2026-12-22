"""Execute the shared speech plan in both host CPython bridges. No native singing."""
import copy, importlib.util, json, os, pathlib, shlex, subprocess, sys, tempfile, unittest
ROOT=pathlib.Path(__file__).resolve().parents[1]
ASSET=ROOT/'Flutter/assets/embedded_python/mobile_teto281.py'
spec=importlib.util.spec_from_file_location('teto314',ASSET);m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
PHRASES=[{'accent':1,'moras':[{'text':'カ','vowel':'a'},{'text':'ー','vowel':'a'},{'text':'ッ','vowel':'cl'},{'text':'ナ','vowel':'a'}],'pause_mora':{}}]
class Speech(unittest.TestCase):
    def test_chunks(self):
        self.assertEqual(m.speech_chunks('こんにちは。よろしく！はい？'),['こんにちは。','よろしく！','はい？'])
        self.assertEqual(m.speech_chunks('あ'*33),['あ'*32,'あ'])
        self.assertEqual(m.speech_chunks('あ\r\nい'),['あ い'])
        self.assertEqual(m.speech_chunks('あ'*31+'𠮷'+'い'),['あ'*31+'𠮷','い'])
    def test_input_limits(self):
        for x in ('',' ','あ'*342,'。'*33,'あ\x00い',None):
            with self.subTest(x=str(x)[:10]),self.assertRaises(ValueError):m.speech_chunks(x)
    def test_actual_legacy_prosody(self):
        p=m.score(PHRASES,1,0,1,1)
        self.assertEqual(m.speech_plan(p),[{'Length':250,'Pitch':63,'Lyric':'か','Intensity':90},{'Length':90,'Pitch':60,'Lyric':'R','Intensity':0},{'Length':125,'Pitch':60,'Lyric':'な','Intensity':90},{'Length':180,'Pitch':60,'Lyric':'R','Intensity':0}])
        self.assertEqual(sum(x['Length'] for x in m.speech_plan(p)),645)
    def test_short_notes_no_midi_requantization(self):
        p={'segments':[{'length':35,'tone':60,'lyric':'あ','intensity':90}], 'length':35,'volume':1}
        self.assertEqual(m.speech_plan(p)[0]['Length'],35)
    def test_invalid_plan(self):
        p=m.score(PHRASES,1,0,1,1)
        for k,v in [('length',0),('tone',97),('intensity',0),('lyric','r'),('lyric','a\n'),('lyric','𠮷'*17),('length',True)]:
            bad=copy.deepcopy(p);bad['segments'][0][k]=v
            with self.subTest(k=k,v=v),self.assertRaises(ValueError):m.speech_plan(bad)
        for changes in [{'length':1},{'volume':float('nan')},{'segments':[]},{'segments':p['segments']*40}]:
            with self.assertRaises(ValueError):m.speech_plan(dict(p,**changes))
    def test_dispatch(self):
        for req in ({'op':'speech_chunks','text':'あ','other':1},{'op':'speech_plan','plan':{'segments':[]}},{'op':'synthesize','text':'あ'}):
            self.assertFalse(json.loads(m.dispatch(json.dumps(req)))['ok'])
    def test_real_cpython_bridges(self):
        harness=(ROOT/'Tests/environment280_aivis_hub.py').read_text().split("write_text(r'''",1)[1].split("''')",1)[0]
        p=m.score(PHRASES,2,0,1,1)
        reqs=[{'op':'speech_chunks','text':'こんにちは。はい！'},{'op':'speech_plan','plan':p},{'op':'speech_plan','plan':dict(p,length=0)},{'op':'speech_plan','plan':p}]
        expected=[json.loads(m.dispatch(json.dumps(r))) for r in reqs]
        self.assertTrue(expected[0]['ok']);self.assertTrue(expected[1]['ok']);self.assertFalse(expected[2]['ok'])
        with tempfile.TemporaryDirectory() as td:
            t=pathlib.Path(td);(t/'harness.c').write_text(harness);files=[]
            for i,r in enumerate(reqs):f=t/f'{i}.json';f.write_text(json.dumps(r));files.append(f)
            flags=shlex.split(subprocess.check_output(['python3-config','--embed','--cflags','--ldflags'],text=True));home=subprocess.check_output(['python3-config','--prefix'],text=True).strip();minor=f'{sys.version_info.major}.{sys.version_info.minor}'
            for i,(bridge,defines) in enumerate([('Core/embedded_python/bridge.c',['-DAVS_PRIVATE_HOME']),('Adapters/iOS/ApplePythonBridge264.c',['-pthread'])]):
                exe=t/f'bridge-{i}';subprocess.run(['cc',*defines,'-DAVS_PY_MINOR="'+minor+'"',str(ROOT/bridge),str(t/'harness.c'),'-o',str(exe),*flags],check=True)
                out=subprocess.check_output([str(exe),home,str(ASSET),*[str(f) for f in files]],text=True,timeout=30,env=dict(os.environ,PYTHONPATH='/invalid',PYTHONHOME='/invalid'))
                self.assertEqual([json.loads(x) for x in out.splitlines()],expected)
    def test_wiring_and_admission_order(self):
        lib=ROOT/'Flutter/lib';src=(lib/'mobile_teto_speech314.dart').read_text();run=src.split('Future<Uint8List> synthesize',1)[1].split('Future<Uint8List> voices',1)[0]
        self.assertLess(run.index('await plans('),run.index('await _session.run('));self.assertIn('digest!=receipt',run);self.assertIn('join.add(await _session.render',run)
        self.assertIn('verifyMobileOpenUtauWave(wav)',src);self.assertIn('mobileTetoBankDigest()',src);self.assertIn('join.finish();check()',src);self.assertIn('await f.rename(target.path)',src)
        self.assertIn('return setupMobileTetoSpeech(context)',(lib/'environment_teto_speech.dart').read_text());self.assertIn('await _mobile.synthesize', (lib/'environment_teto_execution.dart').read_text());self.assertIn('mobileTetoSpeechAvailable',(lib/'speech_docks.dart').read_text());self.assertIn('mobileTetoSpeechAvailable',(lib/'environment_setup.dart').read_text())
if __name__=='__main__':unittest.main(verbosity=2)
