"""Host tests for the bounded legacy solid DAG and multi-output SD planner."""
import base64,copy,json,runpy,struct,sys,unittest,zlib
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/embedded_python';sys.path.insert(0,str(ASSETS));sys.path.insert(0,str(ASSETS/'Packaging-E11c-25.0.zip'))
import avs_graph_e11c4c as graph
from mobile_builtin import dispatch as mobile_dispatch
from dependency_setup import execution
WORK=ROOT/'Flutter/assets/ai_runtime/workflow.py';W=runpy.run_path(str(WORK))
ALIAS='v1-5-pruned-emaonly-fp16.safetensors'
def solid():
    def node(t,**kw):return dict(class_type=t,inputs=kw)
    return {'a':node('EmptyImage',width=7,height=3,batch_size=1,color=0xff0000),'b':node('EmptyImage',width=7,height=3,batch_size=1,color=0x0000ff),'mix':node('AVSBlendSolidImages',a=['a',0],b=['b',0],weight=50),'invert':node('ImageInvert',image=['mix',0]),'saveA':node('SaveImage',images=['mix',0],filename_prefix='Blend'),'saveB':node('SaveImage',images=['invert',0],filename_prefix='反転')}
def batch():
    g=json.loads((ROOT/'Tests/fixtures/diffusion_graph271.json').read_text());g['1']['inputs']['ckpt_name']=ALIAS
    for a,b in [('5','sample2'),('6','decode2'),('7','save2')]:g[b]=copy.deepcopy(g[a])
    g['sample2']['inputs'].update(seed=124,steps=2);g['decode2']['inputs']['samples']=['sample2',0];g['save2']['inputs'].update(images=['decode2',0],filename_prefix='第二画像');return g

def check_png(test,o,rgb):
    data=base64.b64decode(o['png']);test.assertEqual(data[:8],b'\x89PNG\r\n\x1a\n');pos=8;parts=[]
    while pos<len(data):
        n=struct.unpack_from('>I',data,pos)[0];kind=data[pos+4:pos+8];payload=data[pos+8:pos+8+n];test.assertEqual(zlib.crc32(kind+payload)&0xffffffff,struct.unpack_from('>I',data,pos+8+n)[0]);pos+=n+12
        if kind==b'IDAT':parts.append(payload)
    test.assertEqual(zlib.decompress(b''.join(parts)),(b'\0'+rgb.to_bytes(3,'big')*o['width'])*o['height'])
class Tests(unittest.TestCase):
    def test_legacy_prefix(self):
        old=ROOT.parent/'Source/Common/avs_graph_e11c4c.py'
        if old.exists():
            from environment306_pixel_graph import assert_legacy_graph_except_custom
            assert_legacy_graph_except_custom(self)
    def test_solid_both_dispatchers(self):
        req={'op':'builtin','workflow':solid()};a=execution(req,None);b=json.loads(mobile_dispatch(json.dumps(req)))
        self.assertTrue(a['executed'] and b['ok']);self.assertEqual(a['outputs'],b['recipe']['outputs']);self.assertEqual([x['rgb'] for x in a['outputs']],[0x800080,0x7fff7f])
        for o,c in zip(a['outputs'],(0x800080,0x7fff7f)):check_png(self,o,c)
    def test_solid_weight_edges_order(self):
        g=solid()
        for w,c in [(0,0xff0000),(100,0x0000ff)]:
            g['mix']['inputs']['weight']=w;self.assertEqual(graph.builtin_outputs(g)[0]['rgb'],c);self.assertEqual(graph.builtin_outputs(g),graph.builtin_outputs(dict(reversed(list(g.items())))))
    def test_solid_bad_dimensions_weight(self):
        for key,field,value in [('b','width',8),('mix','weight',101),('mix','weight',True),('mix','a',['a',1])]:
            g=solid();g[key]['inputs'][field]=value
            with self.assertRaises(ValueError):graph.builtin_outputs(g)
    def test_solid_unsupported_disconnected_cycle(self):
        for mode in ('unsupported','disconnected','cycle','path'):
            g=solid()
            if mode=='unsupported':g['a']['class_type']='KSampler'
            elif mode=='disconnected':g['orphan']=copy.deepcopy(g['a'])
            elif mode=='cycle':g['mix']['inputs']['a']=['invert',0]
            else:g['saveB']['inputs']['filename_prefix']='../escape'
            self.assertFalse(json.loads(mobile_dispatch(json.dumps({'op':'builtin','workflow':g})))['ok'])
    def test_batch_equivalence_order(self):
        g=batch();plan=W['compile_batch_graph'](json.dumps(g));self.assertEqual(plan['model'],ALIAS);self.assertEqual([o['recipe']['seed'] for o in plan['outputs']],[123,124]);self.assertEqual(plan['outputs'][0]['recipe'],W['compile_graph'](json.dumps({k:g[k] for k in '1234567'})));self.assertEqual(plan,W['compile_batch_graph'](json.dumps(dict(reversed(list(g.items()))))))
    def test_batch_shared_prompt_and_alias_save(self):
        g=batch();g['save3']=copy.deepcopy(g['7']);g['save3']['inputs']['filename_prefix']='duplicate';p=W['compile_batch_graph'](json.dumps(g),'2','new prompt');self.assertEqual([o['recipe']['prompt'] for o in p['outputs']],['new prompt']*3);self.assertEqual(p['outputs'][0]['recipe'],p['outputs'][2]['recipe'])
    def test_batch_bad_branch(self):
        for mode in ('unsupported','cycle','orphan','wrong_port','denoise','bad_label','too_many','alias'):
            g=batch()
            if mode=='unsupported':g['sample2']['class_type']='KSamplerAdvanced'
            elif mode=='cycle':g['decode2']['inputs']['samples']=['decode2',0]
            elif mode=='orphan':g['orphan']=copy.deepcopy(g['4'])
            elif mode=='wrong_port':g['sample2']['inputs']['model']=['1',1]
            elif mode=='denoise':g['sample2']['inputs']['denoise']=.5
            elif mode=='bad_label':g['save2']['inputs']['filename_prefix']='../escape'
            elif mode=='too_many':
                for k in range(3):g['save'+str(k+3)]=copy.deepcopy(g['7'])
            else:
                g['ck2']=copy.deepcopy(g['1']);g['ck2']['inputs']['ckpt_name']='other.safetensors';g['p2']=copy.deepcopy(g['2']);g['p2']['inputs']['clip']=['ck2',1];g['n2']=copy.deepcopy(g['3']);g['n2']['inputs']['clip']=['ck2',1];g['sample2']['inputs'].update(model=['ck2',0],positive=['p2',0],negative=['n2',0]);g['decode2']['inputs']['vae']=['ck2',2]
            with self.subTest(mode=mode),self.assertRaises(ValueError):W['compile_batch_graph'](json.dumps(g))
    def test_batch_dispatch(self):
        req=dict(workflow=json.dumps({'prompt':batch()}),node='',prompt='',batch=True);p=json.loads(W['dispatch'](json.dumps(req)));self.assertTrue(p['ok']);self.assertFalse(p['recipe']['executed']);req['batch']=False;self.assertFalse(json.loads(W['dispatch'](json.dumps(req)))['ok']);req['batch']=True;req['node']='missing';self.assertFalse(json.loads(W['dispatch'](json.dumps(req)))['ok']);req['node']='';req['workflow']='{"a":1,"a":2}';self.assertFalse(json.loads(W['dispatch'](json.dumps(req)))['ok'])
    def test_source_wiring(self):
        a=(ROOT/'Flutter/lib/ai_production.dart').read_text();d=(ROOT/'Flutter/lib/generation_docks.dart').read_text();e=(ROOT/'Flutter/lib/embedded_ai_runtime.dart').read_text();self.assertIn('await a.generateDiffusionBatch',d);self.assertIn('compileInternalWorkflow(w,n,p,batch:true)',d);self.assertIn("if(batch)'batch':true",e);part=a.split('Future<void> generateDiffusionBatch',1)[1].split('void removeGenerated',1)[0];self.assertIn('await worker.generate',part);self.assertIn('_check(epoch);generatedImages=List.unmodifiable(images)',part);self.assertIn('finally{cache.clear();_diffusion=null;}',part);self.assertIn('_diffusion?.cancel()',a);self.assertIn('expectedBackend:backend',part);self.assertIn('currentDiffusionBackend()',part);self.assertIn('同梱ブレンド検査不一致',e)
if __name__=='__main__':unittest.main(verbosity=2)
