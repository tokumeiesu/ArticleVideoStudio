"""Legacy Windows GPU artifact/selection migration. Linux fixture executables; no actual GPU/Windows claims."""
import hashlib,json,os,pathlib,runpy,stat,sys,tempfile,threading,unittest,zipfile
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
J=runpy.run_path(str(ROOT/'Flutter/assets/environment/llama_job.py'));L=J['L'];G=L['choose_gpu'].__globals__;MiB=L['MIB']
class GPU(unittest.TestCase):
 def test_legacy_pins_and_parser(self):
  old=ROOT.parent/'Source/Common/StudioAutoAcceleratorR141ifix14f.cs'
  if old.exists():
   text=old.read_text();self.assertTrue(all(n in text and s in text for rows in L['GPU_ASSETS'].values() for n,s in rows))
  x=L['parse_devices']('Available devices:\n CUDA0: Example (8192 MiB, 7000 MiB free)\n CUDA1: Other (4096 MiB, 3000 MiB free)','cuda')
  self.assertEqual(x,[('CUDA0','Example',7000*MiB),('CUDA1','Other',3000*MiB)])
  self.assertEqual(L['parse_devices']('CPU only','vulkan'),[])
  for bad in ['CUDA0: X (1 MiB, 2 MiB free)','CUDA0: X (4 MiB, 2 MiB free)\nCUDA0: Y (4 MiB, 2 MiB free)']:
   with self.assertRaises(ValueError):L['parse_devices'](bad,'cuda')
  self.assertEqual(L['gpu_need'](512*MiB,16384),5120*MiB)
 def test_real_fixture_install_selection_and_generation(self):
  with tempfile.TemporaryDirectory() as t:
   root=pathlib.Path(t);runtime=root/'runtime';runtime.mkdir();models=root/'models';models.mkdir();job=root/'job';job.mkdir()
   model=b'GGUF'+b'fixture';sha=hashlib.sha256(model).hexdigest();(models/(sha+'.gguf')).write_bytes(model)
   repo,file=J['CANDIDATES'][0];desc=dict(repo=repo,file=file,revision='a'*40,sha=sha,size=len(model),license='apache-2.0');(runtime/'llm-model.json').write_text(json.dumps(desc))
   log=root/'routes';free=root/'free';free.write_text('9000')
   def executable(backend):
    ident={'cuda':'CUDA0','vulkan':'Vulkan0','cpu':None}[backend]
    return f'''#!{sys.executable}
import json,sys,pathlib,os
from http.server import BaseHTTPRequestHandler,HTTPServer
a=sys.argv[1:];ident={ident!r};backend={backend!r}
if a==['--list-devices']:
 assert not any(k.startswith(('LLAMA_','GGML_','HF_')) for k in os.environ)
 print(ident+': Fixture (12000 MiB, '+(pathlib.Path({str(free)!r}).read_text() if backend=='cuda' else '9000')+' MiB free)');sys.exit(0)
assert a[a.index('-ngl')+1]==('99' if ident else '0')
assert (a[a.index('--device')+1] if '--device' in a else None)==ident
with open({str(log)!r},'a') as f:f.write(backend+'\\n')
key=a[a.index('--api-key')+1]
class H(BaseHTTPRequestHandler):
 def reply(self,d):
  assert self.headers['Authorization']=='Bearer '+key
  b=json.dumps(d).encode();self.send_response(200);self.send_header('Content-Length',str(len(b)));self.end_headers();self.wfile.write(b)
 def do_GET(self):self.reply({{'status':'ok'}})
 def do_POST(self):
  d=json.loads(self.rfile.read(int(self.headers['Content-Length'])))
  if self.path=='/apply-template':self.reply({{'prompt':'prompt'}})
  elif self.path=='/tokenize':self.reply({{'tokens':[1,2]}})
  elif self.path=='/v1/chat/completions':self.reply({{'choices':[{{'message':{{'content':backend}},'finish_reason':'stop'}}]}})
  else:raise AssertionError(self.path)
HTTPServer(('127.0.0.1',int(a[a.index('--port')+1])),H).serve_forever()
'''
   def archive(path,items):
    with zipfile.ZipFile(path,'w') as z:
     for name,body in items.items():
      i=zipfile.ZipInfo(name);i.create_system=3;i.external_attr=(stat.S_IFREG|0o700)<<16;z.writestr(i,body)
    return L['digest'](path)
   pins={}
   for b in ('cuda','vulkan'):
    p=root/(b+'.zip');s=archive(p,{'bin/llama-server.exe':executable(b)});pins[b]=((b+'.zip',s),)
   p=root/'cuda-dep.zip';s=archive(p,{'bin/cudart.dll':b'fixture'});pins['cuda']+=((p.name,s),)
   _,pin=L['ASSETS']['win-x64'];cpu=runtime/pin;cpu.mkdir();exe=cpu/'llama-server.exe';exe.write_text(executable('cpu'));exe.chmod(0o700);(cpu/'.avs-receipt.json').write_text(json.dumps(dict(archive_sha256=pin,server=exe.name,files={exe.name:L['digest'](exe)})))
   with patch.dict(G,{'GPU_ASSETS':pins,'windows_host_available':lambda:24*1024*MiB}):
    # Pre-populate exact-hash caches; actual fetch validates them and never uses network.
    for b,rows in pins.items():
     cache=runtime/'accelerators'/b/'archives';cache.mkdir(parents=True)
     for name,sha in rows:(cache/(sha+'.zip')).write_bytes((root/name).read_bytes())
    with patch('urllib.request.build_opener',side_effect=AssertionError('unexpected download')),patch.dict(os.environ,{'GGML_TEST':'ignored'}):
     for b in pins:self.assertTrue(L['install_gpu'](runtime,b));self.assertTrue(L['install_gpu'](runtime,b))
    cuda=L['gpu_target'](runtime,'cuda');self.assertEqual((cuda/'bin/cudart.dll').read_bytes(),b'fixture')
    stop=threading.Event()
    def generate(expected,route):
     (job/'request.json').write_text(json.dumps(dict(messages=[dict(role='system',content='test'),dict(role='user',content='test')],max_tokens=32)))
     (job/'result.json').unlink(missing_ok=True);(job/'admission.json').write_text(json.dumps({'size':len(model),'route':route}));J['run'](runtime,'win-x64',models,job,route,stop);self.assertEqual(json.loads((job/'result.json').read_text())['choices'][0]['message']['content'],expected)
    with patch.dict(J['B'],{'available_memory':lambda:24*1024*MiB}):
     generate('cuda','generate-cuda');free.write_text('10')
     generate('cuda','generate-cuda');generate('vulkan','generate-vulkan');free.write_text('9000')
    # Corrupt CUDA must not trigger another route after admission.
    (cuda/'bin/cudart.dll').write_bytes(b'changed')
    with self.assertRaises(ValueError):generate('cuda','generate-cuda')
    self.assertFalse((job/'result.json').exists());generate('vulkan','generate-vulkan')
    vulkan=L['gpu_target'](runtime,'vulkan');(vulkan/'bin/llama-server.exe').write_text('corrupt')
    with self.assertRaisesRegex(ValueError,'no CPU retry'):generate('cpu','generate-vulkan')
    self.assertFalse((job/'result.json').exists());self.assertEqual(log.read_text().splitlines(),['cuda','cuda','vulkan','vulkan'])
    with patch.dict(G,{'windows_host_available':lambda:1}):self.assertIsNone(L['choose_gpu'](runtime,len(model),16384))
    stop.set()
    with self.assertRaises(RuntimeError):L['install_gpu'](runtime,'cuda',stop)
 def test_wiring(self):
  dart=(ROOT/'Flutter/lib/environment_llama_model.dart').read_text();settings=(ROOT/'Flutter/lib/environment_setup.dart').read_text()
  self.assertIn('setupLlamaAccelerator(context)',settings);self.assertIn('FileLock.exclusive',dart);self.assertIn("'accelerator',report",dart)
  self.assertIn('GPU列挙検査成功（実モデル推論未検査）',dart)
  self.assertIn("platform.environmentLlamaRid=='win-x64'",dart)
if __name__=='__main__':unittest.main(verbosity=2)
