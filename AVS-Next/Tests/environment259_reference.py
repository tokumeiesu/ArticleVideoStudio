"""Actual private CPython executable and legacy resolver test on Linux; no Flutter/OS package installation."""
import hashlib,json,os,pathlib,re,shutil,subprocess,sys,tempfile
ROOT=pathlib.Path(__file__).resolve().parents[1]; assets=ROOT/'Flutter/assets/embedded_python';legacy=pathlib.Path(sys.argv[1]) if len(sys.argv)>1 else None
assert (assets/'bridge.c').read_bytes()==(ROOT/'Core/embedded_python/bridge.c').read_bytes()
if legacy:
 for n in ('avs_dependencies_e11c.py','avs_graph_e11c4c.py'):assert ((assets/n).read_bytes().split(b'\n\n# Next298:',1)[0] if n=='avs_graph_e11c4c.py' else (assets/n).read_bytes())==(legacy/n).read_bytes()
 print('[PASS] exact Avalonia dependency resolver and original graph prefix')
fixture=json.loads(re.search(r"compileInternalWorkflow\(r'''(.*?)'''",(ROOT/'Flutter/lib/embedded_ai_runtime.dart').read_text(),re.S)[1]);req=json.dumps(dict(workflow=json.dumps(fixture),node='2',prompt='日本語の風景'))
if not sys.platform.startswith('linux') or shutil.which('cc') is None:
 print('[SKIP] Linux CPython SDK / compiler unavailable');sys.exit(0)
py=pathlib.Path(sys.executable).resolve();check=subprocess.run([str(py),'-I','-S','-B',str(assets/'install.py'),'--sdk'],capture_output=True,text=True)
if check.returncode==42:print('[SKIP] matching CPython SDK unavailable:',check.stderr.strip());sys.exit(0)
check.check_returncode()
with tempfile.TemporaryDirectory(prefix='avs259-') as td:
 d=pathlib.Path(td);a=d/'assets';shutil.copytree(assets,a);shutil.copyfile(ROOT/'Flutter/assets/ai_runtime/workflow.py',a/'workflow.py');root=d/'日本語 runtime';cmd=[str(py),'-I','-S','-B',str(a/'install.py'),str(root),shutil.which('cc'),str(a)]
 subprocess.run(cmd,check=True);installed=root/'installed';exe=installed/'avs-python-host';m=json.loads((installed/'receipt.json').read_text());assert len(m['files'])>100
 assert m['sources']=={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in a.iterdir() if p.is_file()}
 def verify():
  actual={p.relative_to(installed).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in installed.rglob('*') if p.is_file() and p.name!='receipt.json'};return actual==m['files']
 assert verify();print('[PASS] private executable, stdlib and all receipt hashes')
 def run(mode,request):
  e={'LANG':'C.UTF-8','LC_ALL':'C.UTF-8','PYTHONHOME':'/nonexistent','PYTHONPATH':str(d/'evil')};(d/'evil').mkdir(exist_ok=True);(d/'evil/json.py').write_text('raise RuntimeError("external import")')
  return json.loads(subprocess.check_output([str(exe),str(installed),mode],input=request,text=True,env=e,timeout=30))
 p=run('probe','{}');assert p['resolver'] and p['graph'] and p['isolated'] and p['paths']==[str(installed/'lib'/('python'+m['minor'])),str(installed/'lib'/('python'+m['minor'])/'lib-dynload')];print('[PASS] actual embedded runtime, isolated paths, legacy resolver discovery / missing metadata / rejection')
 r=run('compile',req);assert r['ok'] and r['recipe']['prompt']=='日本語の風景' and r['recipe']['width']==512;dep=r['recipe']['dependencyPlan'];assert not dep['executed'] and not dep['runnable'] and {'torch','safetensors','transformers'}<={x['name'] for x in dep['dependencies']};print('[PASS] actual legacy graph compile and dependency hints; no inference')
 for invalid in ['{}','{"workflow":"{}","node":"","prompt":""}',req.replace('KSampler','Unknown')]:assert run('compile',invalid)['ok'] is False
 print('[PASS] invalid workflow rejection')
 from environment298_graph_batch import solid,batch
 rr=run('execution',json.dumps({'op':'builtin','workflow':solid()}));assert rr['ok'] and [o['rgb'] for o in rr['outputs']]==[0x800080,0x7fff7f]
 rr=run('compile',json.dumps(dict(workflow=json.dumps(batch()),node='',prompt='',batch=True)));assert rr['ok'] and [o['recipe']['seed'] for o in rr['recipe']['outputs']]==[123,124]
 print('[PASS] actual private CPython solid blend and batch compile')
 assert run('compile',req)==r
 if shutil.which('ldd'):
  info=subprocess.check_output(['ldd',str(exe)],text=True);assert str(installed/'lib') in info and 'libpython' in info
 print('[PASS] private libpython linkage and repeat execution with no PATH')
 (a/'probe.py').write_text('def dispatch(request): raise RuntimeError("fixture failure")')
 assert subprocess.run(cmd,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL).returncode!=0 and verify() and run('compile',req)==r
 print('[PASS] failed reconstruction preserves prior working runtime')
 f=installed/'lib'/('python'+m['minor'])/'avs_dependencies_e11c.py';f.write_bytes(f.read_bytes()+b'\n# altered');assert not verify()
 print('[PASS] altered runtime detected by receipt reference check (Dart verifier not executed)')
