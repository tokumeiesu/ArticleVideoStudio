"""Host reference checks; actual Dart worker and Rust tests are separate SDK tests."""
import random, unittest, wave, tempfile, pathlib, hashlib
R=pathlib.Path(__file__).resolve().parents[1]; RATE=16000

def partition(frames,quiet):
    assert 1600<=frames<=RATE*3600
    start=0; out=[]
    while start<frames:
        end=frames
        if frames-start>240*RATE:
            upper=min(start+240*RATE,frames-1600)
            end=max([upper] if not any(upper-30*RATE<=m<=upper for m in quiet) else [m for m in quiet if upper-30*RATE<=m<=upper])
        out.append((start,end));start=end
    return out

class LongAsr(unittest.TestCase):
    def test_exact_partition(self):
        r=random.Random(438)
        for frames in [1600,240*RATE,240*RATE+1,300*RATE,600*RATE,3600*RATE]+[r.randint(1600,3600*RATE) for _ in range(2000)]:
            ranges=partition(frames,sorted(r.randrange(frames) for _ in range(80)))
            self.assertEqual(ranges[0][0],0);self.assertEqual(ranges[-1][1],frames)
            self.assertTrue(all(1600<=b-a<=240*RATE for a,b in ranges));self.assertTrue(all(x[1]==y[0] for x,y in zip(ranges,ranges[1:])))
        self.assertEqual(partition(301*RATE,[230*RATE])[0],(0,230*RATE))
    def test_pcm_reference_roundtrip(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=pathlib.Path(tmp)/'long.wav';frames=601*RATE+19
            data=(b'\x01\x02\xfe\xff'*4096)
            with wave.open(str(p),'wb') as w:
                w.setparams((1,2,RATE,0,'NONE','not compressed'))
                left=frames*2
                while left: n=min(left,len(data));w.writeframesraw(data[:n]);left-=n
            expected=hashlib.sha256(p.read_bytes()[44:]).digest();actual=hashlib.sha256()
            with wave.open(str(p),'rb') as w:
                for a,b in partition(frames,[233*RATE,467*RATE]):
                    w.setpos(a);pcm=w.readframes(b-a);q=p.with_name('chunk.wav')
                    with wave.open(str(q),'wb') as c:c.setparams((1,2,RATE,0,'NONE','not compressed'));c.writeframes(pcm)
                    with wave.open(str(q),'rb') as c:self.assertEqual(c.getnframes(),b-a);actual.update(c.readframes(b-a))
                    q.unlink()
            self.assertEqual(actual.digest(),expected)
    def test_integration_contract(self):
        def read(p):return (R/p).read_text(encoding='utf8')
        asr=read('Flutter/lib/whisper_chunks438.dart');ai=read('Flutter/lib/ai_production.dart');core=read('Core/avs_core/src/lib.rs');wave_src=read('Core/avs_core/src/wave.rs');subs=read('Core/avs_core/src/subtitles436.rs');ui=read('Flutter/lib/subtitles436.dart');dock=read('Flutter/lib/ai_docks.dart')
        for t in ['infer(dir)','await input.setPosition(44+start*2)','await dir.delete(recursive:true)','parseTranscript(result.$2','check();','model!=result.$1']:self.assertIn(t,asr)
        self.assertIn('transcribeChunks438(dir',ai);self.assertIn('duration<=3600.',core);self.assertIn('duration<=3600.',wave_src);self.assertIn('segments",6000',core);self.assertIn('batch438(plan(p,id)?,offset)',subs);self.assertIn("'offset':chosen",ui);self.assertIn('videoMaterialContext438',dock)
        self.assertNotIn('duration>300',ai)
if __name__=='__main__':unittest.main()
