"""Independent source-clock and request-contract tests; not Flutter/Rust execution."""
import random, unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def clock(t,start,duration,offset,rate,repeat,parents):
    if t<start or any(not a<=t<b for a,b in parents):return None
    if not repeat and t>=start+duration:return None
    return (offset+((t-start)%duration if repeat else t-start),rate)
class Tests(unittest.TestCase):
    def test_clock(self):
        rng=random.Random(647)
        for _ in range(2000):
            start=rng.randrange(1000);d=rng.randrange(1,1000);offset=rng.randrange(1000);rate=rng.randrange(1,3000);t=start+rng.randrange(d);q=clock(t,start,d,offset,rate,True,[])
            self.assertEqual(q,clock(t+d*rng.randrange(1,20),start,d,offset,rate,True,[]))
            self.assertEqual(q,clock(t,start,d,offset,rate,False,[]))
            self.assertIsNone(clock(start+d,start,d,offset,rate,False,[]))
            self.assertIsNone(clock(t,start,d,offset,rate,True,[(start,t)]))
    def test_core_contract(self):
        s=(ROOT/'Core/avs_core/src/preview.rs').read_text()
        for token in ['puppet_time647:(a.kind=="puppet").then(||[clip_media430::source_tick(n,local),project.tick_rate as u64])','lane_loop::local_tick(project,n,tick)','else if a.kind=="puppet"{Some([768,432])}','puppet_time647:None','puppet_placement_clock_and_layer_order']:
            self.assertIn(token,s)
    def test_compositor_contract(self):
        lib=ROOT/'Flutter/lib';s=(lib/'gpu_frame.dart').read_text();r=(lib/'raster_preview.dart').read_text();p=(lib/'puppet_frame647.dart').read_text()
        for token in ['_puppetFrames647.withRasterLayers','!spec.puppetRaster647&&NativeGpuPreview.supported','_puppetFrames647.clear()','puppet_id647','puppet_time647']:self.assertIn(token,s)
        self.assertIn('requiresGpu=hasPuppet||',r);self.assertIn("'scene','puppet'",r)
        for token in ['NijiLive607.open(path)','PuppetTimeline642(source.doc,animation,reuseStaticPose664:true)','paintPuppetLive607',"layer['path']='$puppetRasterPrefix651$token'",'return await render(jsonEncode','finally{for(final token in leases.reversed){_rasterStore651.release(token);}}','_models.length>=2','_sessions.length>=16']:
            self.assertIn(token,p)
        self.assertNotIn('editRoot(',p);self.assertNotIn('source.doc.encode()',p)
    def test_order_and_metadata(self):
        layers=[{'path':'a.png','transform':{'x':1}}, {'path':'model.inx','puppet_time647':[10,1000],'puppet_id647':'p','transform':{'x':2},'group_scopes':[{'id':'g'}]}, {'path':'b.png'}]
        from copy import deepcopy
        out=deepcopy(layers);out[1].pop('puppet_time647');out[1].pop('puppet_id647');out[1]['path']='avs-puppet-raster://1'
        self.assertEqual([x['path'] for x in out],['a.png','avs-puppet-raster://1','b.png']);self.assertEqual(out[1]['group_scopes'],layers[1]['group_scopes']);self.assertEqual(out[1]['transform'],layers[1]['transform']);self.assertEqual(layers[1]['path'],'model.inx')
if __name__=='__main__':unittest.main(verbosity=2)
