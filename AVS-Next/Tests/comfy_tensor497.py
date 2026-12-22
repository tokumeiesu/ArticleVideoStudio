"""Real Linux CPU PyTorch checks plus failure and dispatch tests; no mobile GPU claim."""
import json,sys,unittest,importlib.util
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1]; ASSETS=ROOT/'Flutter/assets/embedded_python'
sys.path[:0]=[str(ASSETS),str(ASSETS/'Packaging-E11c-25.0.zip')]
import comfy_probe496 as p
try:
    import torch
except ImportError:
    torch=None

@unittest.skipIf(torch is None,"real host PyTorch required")
class TensorTests(unittest.TestCase):
    def allowed(self,path):
        return Path(path).resolve().is_relative_to(Path(torch.__file__).resolve().parent)
    def test_real_cpu(self):
        r=p.tensor497(torch,self.allowed)
        print('REAL PYTORCH',json.dumps(r),flush=True)
        self.assertTrue(r['native_core']);self.assertTrue(r['cpu_ok'],r)
        self.assertEqual(r['devices'][0]['operations'],['add','matmul','conv2d'])
    def test_native_origin_required(self):
        r=p.tensor497(torch,lambda _:False);self.assertFalse(r['native_core']);self.assertFalse(r['cpu_ok']);self.assertEqual(r['devices'],[])
    def test_numerical_error_rejected(self):
        with patch.object(torch,'matmul',return_value=torch.zeros((2,2))):
            r=p.tensor497(torch,self.allowed);self.assertFalse(r['cpu_ok']);self.assertEqual(r['devices'][0]['operations'],['add']);self.assertIn('numerical mismatch',r['devices'][0]['error'])
    def test_gpu_availability_not_success(self):
        # Force a claim of CUDA availability, but make device transfer explicitly fail.
        original=torch.Tensor.to
        def transfer(t,*args,**kw):
            if args and args[0]=='cuda':raise RuntimeError('fixture GPU transfer failed')
            return original(t,*args,**kw)
        with patch.object(torch.cuda,'is_available',return_value=True),patch.object(torch.Tensor,'to',transfer):
            r=p.tensor497(torch,self.allowed);self.assertTrue(r['cpu_ok']);self.assertEqual(r['devices'][1]['state'],'failed');self.assertTrue(r['devices'][1]['available'])
    def test_wrong_device_rejected(self):
        # Simulate a silent CPU fallback at the transfer API.
        original=torch.Tensor.to
        def transfer(t,*args,**kw):
            if args and args[0]=='cuda':return t
            return original(t,*args,**kw)
        with patch.object(torch.cuda,'is_available',return_value=True),patch.object(torch.Tensor,'to',transfer):
            r=p.tensor497(torch,self.allowed);self.assertEqual(r['devices'][1]['state'],'failed');self.assertIn('unexpected tensor device',r['devices'][1]['error'])
    def test_missing_torch_is_not_ready(self):
        import tempfile
        with tempfile.TemporaryDirectory() as tmp:
            r=p.imports496([], [Path(tmp)],check_tensor=True);self.assertFalse(r['tensor497']['cpu_ok']);self.assertFalse(r['all_imports_ok'])
    def test_dispatch_explicit(self):
        with patch.object(p,'probe496',return_value={'tensor497':{'cpu_ok':False}}) as run:
            r=json.loads(p.dispatch('{"op":"mobile_probe_run497"}'));self.assertTrue(r['ok']);run.assert_called_once_with({'op':'mobile_probe_run497'},check_tensor=True)
    def test_legacy_dispatch_unchanged(self):
        with patch.object(p,'probe496',return_value={}) as run:
            self.assertTrue(json.loads(p.dispatch('{"op":"mobile_probe_run496"}'))['ok']);run.assert_called_once_with({'op':'mobile_probe_run496'})
    def test_approved_import_path_in_fresh_process(self):
        # The host package is deliberately supplied as the approved tree, NOT a mobile wheel.
        import subprocess
        code="""import json,sys;from pathlib import Path
sys.path[:0]=[sys.argv[1],sys.argv[1]+'/Packaging-E11c-25.0.zip'];import comfy_probe496 as p
root=Path(sys.argv[2]);sys.path[:]=[x for x in sys.path if x!=str(root)]
# Torch's other installed dependencies use the same approved root.
r=p.imports496(['torch'],[root],check_tensor=True);print(json.dumps(r));assert r['tensor497']['cpu_ok'],r
"""
        proc=subprocess.run([sys.executable,'-B','-c',code,str(ASSETS),str(Path(torch.__file__).resolve().parents[1])],capture_output=True,text=True,timeout=60)
        self.assertEqual(proc.returncode,0,proc.stdout+proc.stderr)
        r=json.loads(proc.stdout.strip().splitlines()[-1]);self.assertTrue(r['all_imports_ok']);self.assertIn('torch._C',r['native_extensions'])
    def test_concat_size_and_dispatch(self):
        code='\n'.join((ASSETS/n).read_text() for n in ('comfy_source480.py','comfy_frontend481.py','comfy_mobile492.py','comfy_mobile493.py','comfy_native494.py','comfy_native495.py','comfy_probe496.py'));self.assertLess(len(code.encode()),100000);ns={};exec(code,ns);self.assertTrue(callable(ns['tensor497']))
if __name__=='__main__':unittest.main(verbosity=2)
