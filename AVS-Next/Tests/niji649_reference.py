"""Independent time/hand-off reference and source integration checks, not native execution."""
import json, random, tempfile, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
class Tests(unittest.TestCase):
    def test_fractional_time(self):
        rng=random.Random(649)
        from fractions import Fraction
        for _ in range(2000):
            rate=rng.randrange(120,1000001);fps=rng.choice([24,25,30,48,50,60,120]);i=rng.randrange(100000);local=rng.randrange(10000000)
            self.assertEqual(Fraction(local*fps+(i*rate)%fps,rate*fps),Fraction(local,rate)+Fraction(i,fps)-Fraction(i*rate//fps,rate))
    def test_bounded_protocol(self):
        with tempfile.TemporaryDirectory() as temp:
            d=Path(temp);request=d/'request.json';reply=d/'reply.json'
            for idx in range(30):
                pending=d/'request.partial';pending.write_text(json.dumps({'index':idx,'layers':[{'path':'same.inx','puppet_id647':'A'},{'path':'same.inx','puppet_id647':'B'}]}));pending.rename(request)
                self.assertFalse(reply.exists());data=json.loads(request.read_text());self.assertEqual(data['index'],idx)
                registry={f'avs-puppet-raster://{idx*2+i+1}':bytes(768*432*4) for i in range(2)}
                paths=list(registry)
                (d/'reply.partial').write_text(json.dumps({'index':idx,'paths':paths}));(d/'reply.partial').rename(reply)
                answer=json.loads(reply.read_text());self.assertEqual(answer['index'],idx)
                self.assertTrue(all(p in registry for p in answer['paths']))
                request.unlink();reply.unlink();registry.clear()
                self.assertEqual(list(d.iterdir()),[])
    def test_all_output_sinks_share_walk(self):
        core=ROOT/'Core/avs_core/src';seq=(core/'frame_sequence.rs').read_text();movie=(core/'movie.rs').read_text();mp4=(core/'mp4_pipe.rs').read_text()
        self.assertIn('frame_sequence::walk',movie);self.assertIn('frame_sequence::walk',mp4);self.assertGreaterEqual(seq.count('walk(p,plan'),2)
        for token in ['puppet_export649::available(job)','puppet_export649::request(job,&visuals,index,plan.fps,width,height)','transform:v.transform','group_scopes:v.group_scopes','raster.is_some()||previous.as_ref()','drop(raster);','check_sources(&plan.stamps)']:
            self.assertIn(token,seq)
        self.assertLess(seq.index('drop(raster);'),seq.index('sink(index,tick,&pixels,changed)'))
        self.assertIn('live capture cannot be used in offline export',seq)
    def test_bridge_safety_wiring(self):
        lib=ROOT/'Flutter/lib';bridge=(lib/'puppet_export649.dart').read_text();gpu=(lib/'gpu_frame.dart').read_text();rust=(ROOT/'Core/avs_core/src/puppet_export649.rs').read_text()
        self.assertIn('_gpuJob(()=>PuppetExport649.run(project,request',gpu)
        for token in ['PuppetFrameCache647(rasterStore651:rasterStore651)','cancelled650:','await waitConsumed()','await worker','cache.clear();await dir.delete','published=true','reply.partial']:self.assertIn(token,bridge)
        for token in ['puppet_animation648','puppet_id647','rational(time,index,fps)','response index mismatch','response count mismatch','puppet_raster651::snapshot(path)?','Duration::from_secs(120)','job.check()?','impl Drop for RasterFrame']:self.assertIn(token,rust)
        self.assertNotIn('check();await Future<void>.delayed',bridge.split('Future<void> waitConsumed()')[1].split('try{')[0])
if __name__=='__main__':unittest.main(verbosity=2)
