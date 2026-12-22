"""SDK-independent Next-to-legacy contract and optional native Linux fixture tests."""
import importlib.util, json, pathlib, subprocess, sys, tempfile, shutil, unittest, wave
ROOT=pathlib.Path(__file__).resolve().parents[1]
WORK=ROOT/'Flutter/assets/daw_runtime'
spec=importlib.util.spec_from_file_location('score_bridge',WORK/'score_bridge.py'); bridge=importlib.util.module_from_spec(spec);spec.loader.exec_module(bridge)

def score():return {'ppq':480,'end':960,'tempos':[{'tick':0,'us':500000},{'tick':480,'us':1000000}], 'programs':[0]*16,'notes':[{'id':1,'track':0,'channel':0,'pitch':60,'velocity':127,'start':0,'length':480,'lyric':'あ'},{'id':2,'track':0,'channel':0,'pitch':67,'velocity':90,'start':480,'length':480,'lyric':'い'}]}
class Tests(unittest.TestCase):
    def test_sample_clock(self):
        self.assertEqual(bridge.plan(score()),{'frames':96000,'notes':[[0,24000,0,60,127],[24000,72000,0,67,90]]})
    def test_bad_score(self):
        for edit in (lambda s:s['tempos'].reverse(),lambda s:s['notes'][0].update(length=0),lambda s:s.update(end=10000000)):
            s=score();edit(s)
            with self.assertRaises(ValueError):bridge.plan(s)
    def test_openutau_actual_ustx_conversion(self):
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td); request=p/'request.json'; request.write_text(json.dumps({'score':score(),'track':0,'channel':0,'config':{'singer':'fixture','phonemizer':'fixture','source':'fixture','license':'fixture'}}),encoding='utf8')
            legacy,config,output=[p/x for x in ('score.json','config.json','vocal.ustx')]
            subprocess.run([sys.executable,'-I','-B',str(WORK/'score_bridge.py'),'vocal',str(request),str(legacy),str(config)],check=True,capture_output=True)
            subprocess.run([sys.executable,'-I','-B',str(WORK/'MidiR129a/openutau.py'),'openutau-project',str(legacy),str(output),'--extra',str(config)],check=True,capture_output=True)
            result=json.loads(output.read_text(encoding='utf8'))
            self.assertEqual([(n['position'],n['duration'],n['lyric']) for n in result['voice_parts'][0]['notes']],[(0,480,'あ'),(480,480,'い')]);self.assertEqual([x['bpm'] for x in result['tempos']],[120,60])

def native():
    # Old exact fixture and exact worker, staged outside the canonical tree.
    with tempfile.TemporaryDirectory() as td:
        p=pathlib.Path(td)
        for f in (ROOT/'Tests/legacy_daw_worker').iterdir():shutil.copyfile(f,p/f.name)
        shutil.copyfile(WORK/'Daw367/plugin.py',p/'plugin.py')
        for test in ('test_instrument376.py','test_live_plugin.py','test_automation380.py'):
            subprocess.run([sys.executable,'-B',str(p/test)],check=True,timeout=60)
        # Exercise the real offline Next plan -> native CLAP render path, not only legacy fixture JSON.
        plugin=p/'instrument.clap';subprocess.run(['cc','-shared','-fPIC','-O2',str(p/'test_instrument376.c'),'-o',str(plugin)],check=True)
        plan=p/'next-plan.json';plan.write_text(json.dumps(bridge.plan(score())),encoding='utf8');out=p/'next.wav'
        subprocess.run([sys.executable,'-I','-B',str(p/'plugin.py'),'--instrument',str(plugin),str(plan),str(out),'test.avs.instrument'],check=True,timeout=30)
        import numpy as np
        with wave.open(str(out),'rb') as f:
            assert (f.getframerate(),f.getnchannels(),f.getnframes())==(48000,2,96000);pcm=np.frombuffer(f.readframes(96000),dtype='<i2').reshape(-1,2)
        assert np.any(pcm[:72000]) and not np.any(pcm[72000:]);print('[PASS] Next score -> native CLAP -> 48 kHz stereo WAV')
        # Native effect uses exactly the legacy plugin.py offline entry point as Flutter.
        effect=p/'effect.clap';subprocess.run(['cc','-shared','-fPIC','-O2',str(p/'test_automation380.c'),'-o',str(effect)],check=True)
        effected=p/'effected.wav';subprocess.run([sys.executable,'-I','-B',str(p/'plugin.py'),str(effect),str(out),str(effected),'test.avs.automation'],check=True,timeout=30)
        with wave.open(str(effected),'rb') as f:actual=np.frombuffer(f.readframes(f.getnframes()),dtype='<i2').reshape(-1,2)
        assert actual.shape==pcm.shape and np.array_equal(actual,pcm);print('[PASS] native CLAP offline effect PCM output')
if __name__=='__main__':
    suite=unittest.defaultTestLoader.loadTestsFromTestCase(Tests)
    if not unittest.TextTestRunner(verbosity=2).run(suite).wasSuccessful():sys.exit(1)
    if '--native' in sys.argv:native()
