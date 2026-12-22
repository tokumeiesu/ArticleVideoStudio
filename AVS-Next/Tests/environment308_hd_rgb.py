"""Bounded full-resolution selected RGB, exact legacy pixel and transport tests."""
import json,random,unittest,shutil
from unittest.mock import patch
import environment306_pixel_graph as old
from environment306_pixel_graph import A,ROOT,node,pixels,request,mobile,execution,assert_legacy_graph_except_custom
from avs_graph_e11c4c import selected_pixel_plan,builtin_pixel_dag

def rows(w,h,r):return dict(width=w,height=h,rgb_hex=r.randbytes(w*h*3).hex())
def single(w=1024,h=1024):
    return dict(op='pixel_graph',workflow={'a':node('AVSLoadImage'),'inv':node('ImageInvert',image=['a',0]),'s':node('SaveImage',images=['inv',0],filename_prefix='HD')},images={'a':rows(w,h,random.Random(308))})
def four():
    r=random.Random(308);g={};images={}
    for i in range(4):
        k=f'i{i}';images[k]=rows(512,512,r);g[k]=node('AVSLoadImage')
    g['mix']=node('AVSBlendSolidImages',a=['i0',0],b=['i1',0],weight=25)
    g['mix2']=node('AVSBlendSolidImages',a=['i2',0],b=['i3',0],weight=75)
    g['inv']=node('ImageInvert',image=['mix',0])
    g['repeat']=node('AVSBlendSolidImages',a=['mix2',0],b=['mix2',0],weight=50)
    for i,k in enumerate(('mix','inv','mix2','repeat')):g['s'+str(i)]=node('SaveImage',images=[k,0],filename_prefix=k)
    return dict(op='pixel_graph',workflow=g,images=images)

class HighResolution(unittest.TestCase):
    def test_legacy_preserved(self):
        assert_legacy_graph_except_custom(self)
    def test_1024_full_pixels_and_transport(self):
        q=single();raw=json.dumps(q);reply=mobile(raw);self.assertGreater(len(reply.encode()),2097152);self.assertLess(len(reply.encode()),5242880);self.assertLess(len(raw.encode()),12000000)
        r=json.loads(reply)['recipe']['outputs'][0];self.assertEqual((r['width'],r['height']),(1024,1024));self.assertEqual(pixels(r),bytes(255-x for x in bytes.fromhex(q['images']['a']['rgb_hex'])))
    def test_four_512_inputs_outputs_and_repeated_edges(self):
        q=four();raw=json.dumps(q);r=execution(q,None)['outputs'];self.assertLess(len(raw.encode()),12000000);self.assertGreater(len(json.dumps(r).encode()),2097152);self.assertLess(len(json.dumps(r).encode()),5242880)
        a,b,c,d=[bytes.fromhex(q['images'][f'i{i}']['rgb_hex']) for i in range(4)];m=bytes((x*75+y*25+50)//100 for x,y in zip(a,b));n=bytes((x*25+y*75+50)//100 for x,y in zip(c,d));self.assertEqual([pixels(o) for o in r],[m,bytes(255-x for x in m),n,n]);self.assertEqual(r,builtin_pixel_dag(dict(reversed(list(q['workflow'].items()))),q['images']))
    def test_aggregate_input_budget(self):
        q=single();q['workflow']['b']=node('AVSLoadImage');q['images']['b']=rows(1,1,random.Random(0));q['workflow']['s2']=node('SaveImage',images=['b',0],filename_prefix='tiny')
        with self.assertRaisesRegex(ValueError,'input pixel budget'):selected_pixel_plan(q['workflow'],q['images'])
    def test_aggregate_output_budget_before_png(self):
        q=single();q['workflow']['s2']=node('SaveImage',images=['a',0],filename_prefix='original')
        with patch('avs_graph_e11c4c._png_pixels',side_effect=AssertionError('PNG must not run')):
            with self.assertRaisesRegex(ValueError,'output pixel budget'):builtin_pixel_dag(q['workflow'],q['images'])
    def test_dimension_and_tensor_bounds(self):
        q=single(1025,1)
        with self.assertRaisesRegex(ValueError,'width'):selected_pixel_plan(q['workflow'],q['images'])
        q=single(129,1)
        with self.assertRaises(ValueError):selected_pixel_plan(q['workflow'],q['images'],limit=128)
    def test_rectangular_blend_and_duplicate_sinks(self):
        q=request(1024,256,bytes([40,50,60])*(1024*256),bytes([200,210,220])*(1024*256));q['workflow']['sc']=node('SaveImage',images=['mix',0],filename_prefix='duplicate');q['workflow']['sd']=node('SaveImage',images=['a',0],filename_prefix='original');r=execution(q,None)['outputs'];m=bytes([80,90,100])*(1024*256);self.assertEqual([pixels(o) for o in r],[m,bytes(255-x for x in m),m,bytes([40,50,60])*(1024*256)])
    def test_source_wiring(self):
        lib=ROOT/'Flutter/lib';g=(lib/'generation_docks.dart').read_text();self.assertIn('rgbSize=256',g);self.assertIn('DropdownMenuItem(value:1024',g);self.assertIn('totalPixels>1024*1024',g)
        self.assertIn('totalPixels>1024*1024',(lib/'ai_production.dart').read_text());self.assertIn('dimensionLimit:1024',(lib/'embedded_ai_runtime.dart').read_text())
        for p in [A/'bridge.c',ROOT/'Core/embedded_python/bridge.c',ROOT/'Adapters/iOS/ApplePythonBridge264.c',A/'windows_host.py',lib/'environment_embedded_python.dart']:self.assertIn('5242880',p.read_text())
        self.assertEqual((A/'bridge.c').read_bytes(),(ROOT/'Core/embedded_python/bridge.c').read_bytes())
    @unittest.skipUnless(shutil.which('cc') and shutil.which('python3-config'),'C embedding SDK required')
    def test_large_reply_private_host_windows_entry_and_both_bridges(self):
        # Reuse the exact previous integration harness with a worst-case-size fixture.
        with patch.object(old,'big_request',return_value=four()):old.PixelTests('test_private_host_and_both_bridges').test_private_host_and_both_bridges()

if __name__=='__main__':unittest.main(verbosity=2)
