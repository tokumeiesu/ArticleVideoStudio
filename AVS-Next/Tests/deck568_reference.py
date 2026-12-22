"""Independent allocation references and source wiring. Not Rust/Flutter runtime tests."""
import random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def read(p):return (ROOT/p).read_text(encoding='utf8')
def allocate(old,minimum,total):
    extra=total-sum(minimum)
    if extra<0: raise ValueError('too short')
    w=sum(old);c=prev=0;out=[]
    for v,m in zip(old,minimum):
        c+=v;part=extra*c//w;out.append(m+part-prev);prev=part
    return out
class Deck568(unittest.TestCase):
    def test_exact_allocation(self):
        rng=random.Random(568)
        for _ in range(3000):
            n=rng.randint(1,128);old=[rng.randint(1,600000) for _ in range(n)];minimum=[rng.randint(1,old[i]) for i in range(n)];total=sum(minimum)+rng.randint(0,10000000)
            out=allocate(old,minimum,total);self.assertEqual(sum(out),total);self.assertTrue(all(x>=m for x,m in zip(out,minimum)))
        with self.assertRaises(ValueError):allocate([1,2],[5,6],10)
    def test_fit_wiring_and_static_guard(self):
        c=read('Core/avs_core/src/deck560.rs');m=read('Core/avs_core/src/lib.rs');a=read('Flutter/lib/deck_ai561.dart')
        for v in ['allocate568','fit requires unanimated slide folder','fit cannot rescale timed or dynamic media','for shrink in [true,false]','fit total mismatch','deckCaption568']:self.assertIn(v,c)
        self.assertIn('Command::FitDeck568',m);self.assertIn("'op':'fit_deck568'",a);self.assertIn('!=requested',a)
    def test_real_asr_path_and_cleanup(self):
        a=read('Flutter/lib/deck_ai561.dart');u=read('Flutter/lib/ai_docks.dart')
        for v in ['WhisperJob()','prepare_media_analysis','transcribeChunks438','infer:worker.transcribe','renderSubtitle437','worker.cancel()','before.size!=after.size','await job.delete(recursive:true)']:self.assertIn(v,a)
        self.assertIn('setupWhisperModel(context)',u);self.assertNotIn('ナレーション生成と字幕生成は別々に指示してください',u)
    def test_caption_guard_and_ordinary_nodes(self):
        c=read('Core/avs_core/src/deck560.rs')
        for v in ['untrimmed slide narration required','narration file duration changed','remove existing slide captions first','cue.start>=last','cue.end<=n.duration','raster::validate_png(&cue.path)?==[1280,720]','p.range(&parent,&lane_id,start,duration)?','"deckCaption568":true']:self.assertIn(v,c)
    def test_motion_reuses_existing_validators(self):
        c=read('Core/avs_core/src/deck560.rs');a=read('Flutter/lib/deck_ai561.dart')
        for v in ['deck_motion566::animate(p,&id,animation,ticks)','deck_motion566::set_push(p,slide,push)','deck_motion566::morph(p,slide,ticks)','animation target outside slide']:self.assertIn(v,c)
        for v in ['deckMotionRequested568(instruction568)','motion:$oid','transition:$id']:self.assertIn(v,a)
if __name__=='__main__':unittest.main(verbosity=2)
