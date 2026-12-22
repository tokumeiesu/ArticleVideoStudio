"""Host ABI tests for repeated note calls on one mobile CORE session, plus
actual bounded desktop score cache. Dart worker protocol is source-checked;
actual mobile isolate execution requires Flutter and target CORE."""
import ctypes as C, pathlib, runpy, unittest
import environment275_android_voice as fixture
ROOT=pathlib.Path(__file__).resolve().parents[1]
class NativeReuse(unittest.TestCase):
    def test_both_abis_session_reuse(self):
        for linked in (False,True):
            class Native(fixture.Native):LINKED=linked
            Native.setUpClass()
            try:
                t=Native();t.setUp();s=t.session()
                try:
                    for _ in range(4):
                        q=C.c_void_p();wav=C.c_void_p();size=C.c_size_t()
                        try:
                            self.assertEqual(t.query(s,'こんにちは。'.encode(),3,C.byref(q)),0)
                            self.assertEqual(t.synth(s,b'{"speedScale":1.5,"volumeScale":0.5}',3,C.byref(size),C.byref(wav)),0)
                            self.assertEqual(C.string_at(wav,size.value)[44:],b'\x20\x00')
                        finally:t.json_free(q);t.wav_free(wav)
                        self.assertEqual(t.l.fixture_live(),3)
                    t.l.fixture_fail(9);wav=C.c_void_p();size=C.c_size_t()
                    self.assertNotEqual(t.synth(s,b'{"speedScale":1.5,"volumeScale":0.5}',3,C.byref(size),C.byref(wav)),0)
                    self.assertFalse(wav.value);self.assertEqual(t.l.fixture_live(),3)
                finally:t.close(s)
                t.l.fixture_fail(0);t.close(t.session());t.tearDown()
            finally:Native.tearDownClass()
class Cache(unittest.TestCase):
    def setUp(self):self.C=runpy.run_path(str(ROOT/'Flutter/assets/environment/aivis_run.py'))['ScoreSources']
    def test_lru_and_limit(self):
        c=self.C(10);c.put((7,'a'),b'aaaa');c.put((7,'b'),b'bbbb');self.assertEqual(c.get((7,'a')),b'aaaa');c.put((7,'c'),b'cccc');self.assertIsNone(c.get((7,'b')));self.assertEqual(c.bytes,8)
        c.put((7,'a'),b'x');self.assertEqual(c.bytes,5);c.put((7,'large'),b'x'*11);self.assertIsNone(c.get((7,'large')));self.assertEqual(c.bytes,5)
    def test_style_and_reset(self):
        c=self.C();c.put((7,'a'),b'abc');self.assertIsNone(c.get((8,'a')));self.assertIsNone(c.get((7,'b')));c.clear();self.assertEqual(c.bytes,0);self.assertIsNone(c.get((7,'a')))
    def test_entry_limit(self):
        c=self.C();[c.put((7,str(i)),b'x') for i in range(300)];self.assertEqual(len(c.rows),128);self.assertEqual(c.bytes,128);self.assertIsNone(c.get((7,'0')))
    def test_worker_wiring(self):
        lib=ROOT/'Flutter/lib';voice=(lib/'bundled_voice.dart').read_text();common=(lib/'voice_score295.dart').read_text();aivis=(lib/'aivis_score296.dart').read_text()
        self.assertIn('existingSession:session.value',voice);self.assertIn('existingSession==null&&session.value!=nullptr',voice);self.assertIn('commands?.send(null)',voice);self.assertIn('onExit:replies.sendPort',voice);self.assertIn('inferenceMemory.runModel(InferenceWork.speech,size,()=>_runVoiceScoreWorker',voice);self.assertIn('renderVoiceScorePieces',voice);self.assertIn('renderVoiceScorePieces',aivis)
        self.assertIn('(n.lyric,n.midi,n.length,n.intensity)',common);self.assertIn('verifyVoiceScoreWave(VoiceScore',common);self.assertIn('finally{cache.clear();}',common);self.assertIn('sources.get(note.lyric)',aivis);self.assertIn('finally{sources.clear();prepared.clear();}',aivis)
if __name__=='__main__':unittest.main(verbosity=2)
