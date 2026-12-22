"""ComfyUI saved physical GPU route: real owned worker processes with mock APIs."""
import hashlib,json,os,pathlib,runpy,shutil,sys,threading,types,unittest
from unittest.mock import patch
import environment553_vulkan_llama_identity as V
import environment553_metal_worker_identity as M
A=V.A;B=A.parent/'embedded_python';N=runpy.run_path(str(B/'comfy_llama534.py'));W=runpy.run_path(str(B/'comfy_whisper532.py'));R=V.M

def assets(job):
    a=job/'assets';shutil.copytree(A,a)
    for name in ('comfy_llama534.py','comfy_whisper532.py','comfy_diffusion533.py'):shutil.copy2(B/name,a/name)
    return a

def comfy():
    c=types.ModuleType('comfy');c.model_management=types.SimpleNamespace(throw_exception_if_processing_interrupted=lambda:None,unload_all_models=lambda:None,soft_empty_cache=lambda:None);return c

def setup_llama(job,rid,backend,exe,selector):
    ai=job/'ai';root=ai/'llama'/rid;root.mkdir(parents=True);models=ai/'models/llama';models.mkdir(parents=True)
    data=b'GGUF'+bytes(40);sha=hashlib.sha256(data).hexdigest();(models/(sha+'.gguf')).write_bytes(data)
    (root/'llm-model.json').write_text(json.dumps({'source':'local','file':'own.gguf','size':len(data),'sha':sha}))
    target,identity,name=V.L['profile'](root,rid,backend);stage=job/'stage';stage.mkdir();shutil.copy2(exe,stage/name);R['publish'](stage,target,identity,stage/name)
    setup=job/'setup';setup.mkdir();runpy.run_path(str(A/'llama_job.py'))['run'](root,rid,models,setup,'accelerator-proof538-'+backend,threading.Event(),selector)
    pref=root/'normal-cuda552.txt';pref.write_text(backend+':'+(setup/(backend+'-identity553.txt')).read_text());return ai,pref

class VulkanComfy(V.VulkanWorker):
    def test_comfy_saved_vulkan_reordered(self):
        j=self.job();a=assets(j);beat=j/'beat';beat.touch()
        with patch.dict(os.environ,{'AVS_TEST_EXPECT_GPU':'VulkanB'}):
            ai,pref=setup_llama(j,'linux-x64','vulkan',self.exe,'vulkan:select:1')
            with patch.dict(sys.modules,{'comfy':comfy()}),patch.dict(os.environ,{'AVS_TEST_REVERSE_GGML':'1'}):
                node=N['build_node534'](ai,'linux-x64',a,beat,W['Stop532'])()
                text,receipt=node.generate('system instruction','hello','vulkan-proof538',32,use_saved_gpu=True)
                self.assertEqual(text,'あ');self.assertEqual(json.loads(receipt)['physical_identity554'],pref.read_text())
                self.assertFalse(json.loads(receipt)['gpu_kernel_proof'])
                for extra in ('AVS_TEST_DUP_PCI','AVS_TEST_VK_CHANGE'):
                    with patch.dict(os.environ,{extra:'1'}),self.assertRaises(RuntimeError):node.generate('system instruction','hello','vulkan-proof538',32,use_saved_gpu=True)
                self.assertFalse((j/'avs-native-active532').exists());self.assertEqual(list(j.glob('avs-comfy-llama-*')),[])
                for backend,index in [('vulkan-proof538',1),('vulkan',-1)]:
                    with self.assertRaises(ValueError):node.generate('system instruction','hello',backend,32,index,True)
                pref.write_text('auto')
                with self.assertRaises(ValueError):node.generate('system instruction','hello','vulkan-proof538',32,use_saved_gpu=True)
    def test_child_rejects_changed_preference(self):
        j=self.job();a=assets(j);beat=j/'beat';beat.touch();ai,pref=setup_llama(j,'linux-x64','vulkan',self.exe,'vulkan:select:1');saved=pref.read_text();pref.write_text('vulkan:'+V.IDS[0]);job=j/'work';job.mkdir();(job/'request.json').write_text(json.dumps(V.REQUEST))
        with self.assertRaises(RuntimeError):N['execute534'](ai,'linux-x64',a,job,beat,'vulkan-proof538',W['Stop532'](beat,lambda:None),physical=saved)
        self.assertFalse((job/'result.json').exists())

class MetalComfy(M.MetalWorker):
    def test_comfy_saved_metal_llama_and_whisper(self):
        import torch
        j=self.job();a=assets(j);beat=j/'beat';beat.touch();rid='osx-arm64'
        with patch.dict(os.environ,{'AVS_TEST_METAL_ID':M.ID}),patch.dict(sys.modules,{'comfy':comfy()}):
            ai,pref=setup_llama(j,rid,'metal',self.llama,'metal:select');node=N['build_node534'](ai,rid,a,beat,W['Stop532'])()
            text,receipt=node.generate('system instruction','hello','metal-proof538',32,use_saved_gpu=True);self.assertEqual(text,'あ');self.assertEqual(json.loads(receipt)['physical_identity554'],'metal:'+M.ID)
            root=ai/'whisper'/rid;root.mkdir(parents=True);model=j/'own.bin';model.write_bytes(b'fixture');name='local:'+json.dumps({'path':str(model),'size':7,'sha256':hashlib.sha256(b'fixture').hexdigest()})
            target,identity,exe=M.W['profile'](root,rid,'metal');stage=j/'stage2';stage.mkdir();shutil.copy2(self.whisper,stage/exe);R['publish'](stage,target,identity,stage/exe)
            setup=j/'setup2';setup.mkdir();runpy.run_path(str(A/'whisper_job.py'))['run'](root,rid,j, name,setup,'setup',threading.Event(),'metal','metal:select')
            rec=root/'model-selection.json';rec.write_text(json.dumps({'backend':'metal','name':name,'metal_boot553':(setup/'metal-identity553.txt').read_text()}))
            whisper=W['build_node532'](ai,rid,a,beat)();audio={'sample_rate':16000,'waveform':torch.zeros(1,1,16000)};text,_=whisper.transcribe(audio,use_saved_gpu=True);self.assertEqual(text,'GPU fixture')
            for extra in ({'AVS_TEST_METAL_ID':M.OTHER},{'AVS_TEST_METAL_CHANGE':'1'}):
                with patch.dict(os.environ,extra):
                    with self.assertRaises(RuntimeError):node.generate('system instruction','hello','metal-proof538',32,use_saved_gpu=True)
                    with self.assertRaises(RuntimeError):whisper.transcribe(audio,use_saved_gpu=True)
            self.assertFalse((j/'avs-native-active532').exists());self.assertEqual(list(j.glob('avs-comfy-whisper-*')),[])
            with self.assertRaises(ValueError):whisper.transcribe(audio,device_index=0,use_saved_gpu=True)
            rec.write_text(json.dumps({'backend':'metal','name':name}))
            with self.assertRaises(ValueError):whisper.transcribe(audio,use_saved_gpu=True)

class Selectors(unittest.TestCase):
    def test_invalid_saved_records(self):
        for record in ({},{'backend':'metal','metal_boot553':'select'},{'backend':'vulkan','metal_boot553':M.ID},{'backend':'cuda','cuda_uuid552':'GPU-invalid'},{'backend':'metal','cuda_uuid552':'x','metal_boot553':M.ID}):
            with self.assertRaises(ValueError):R['saved_whisper_gpu554'](record)
    def test_cuda_forwarding_mock_driver(self):
        identity='GPU-00000000-0000-0000-0000-000000000001';g=R['require_cuda_uuid552'].__globals__
        with patch.dict(g,{'cuda_ids552':lambda:[identity]}):
            self.assertEqual(R['saved_whisper_gpu554']({'backend':'cuda','cuda_uuid552':identity}),identity)
            self.assertEqual(R['gpu_selection553']('cuda',identity),(-1,identity,None,None))
    def test_receipt_tamper(self):
        import tempfile
        with tempfile.TemporaryDirectory() as d:
            j=pathlib.Path(d);m={'sha':'a'*64};record={'result':{'choices':[{'message':{'content':'text'},'finish_reason':'stop'}]},'backend':'vulkan-proof538','device':'vulkan','model_sha':m['sha'],'gpu_kernel_proof':False,'gpu_graph_completion538':True,'physical_identity554':'vulkan:'+V.IDS[0]};(j/'result.json').write_text(json.dumps(record))
            with self.assertRaises(ValueError):N['result534'](V.L['M']|{'read_json':lambda p,*a:json.loads(p.read_text())},j,m,'vulkan-proof538',physical='vulkan:'+V.IDS[1])
if __name__=='__main__':unittest.main(verbosity=2)
