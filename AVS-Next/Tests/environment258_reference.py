"""Actual 258 model metadata, resume and owned HTTP process; fixture GGUF/server only."""
import hashlib,io,json,os,pathlib,runpy,sys,tempfile,threading,time
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1]
J=runpy.run_path(str(ROOT/'Flutter/assets/environment/llama_job.py'));L=J['L'];stop=threading.Event()
repo,file=J['CANDIDATES'][0];payload=b'GGUF'+bytes(range(251))*100;sha=hashlib.sha256(payload).hexdigest();size=len(payload)
meta=dict(id=repo,sha='a'*40,private=False,gated=False,cardData={'license':'apache-2.0'},siblings=[{'rfilename':file,'lfs':{'size':size,'sha256':sha}}]);m=J['descriptor'](json.dumps(meta),repo,file)
def fail(fn):
    try:fn()
    except (ValueError,RuntimeError,OSError,KeyError,TypeError):return
    raise AssertionError('unexpected success')
for k,v in [('id','bad'),('sha','main'),('private',True),('gated','auto'),('cardData',{'license':'unknown'}),('siblings',[])]:fail(lambda:J['descriptor'](json.dumps(dict(meta,**{k:v})),repo,file))
assert all(a in (ROOT.parent/'Source/Common/StudioAutoSetupR141ifix6.cs').read_text() for pair in J['CANDIDATES'] for a in pair) if (ROOT.parent/'Source/Common/StudioAutoSetupR141ifix6.cs').exists() else True
print('[PASS] legacy recommendation list; strict public exact-file, revision, license, SHA, size metadata')
class Response(io.BytesIO):
    def __init__(self,body,status,headers):super().__init__(body);self.status=status;self.headers=headers
class Opener:
    def __init__(self,offset):self.offset=offset
    def open(self,req,timeout):
        assert req.full_url==f'https://huggingface.co/{repo}/resolve/{m["revision"]}/{file}' and req.get_header('Range')==f'bytes={self.offset}-'
        return Response(payload[self.offset:],206,{'Content-Range':f'bytes {self.offset}-{size-1}/{size}','Content-Length':str(size-self.offset)})
with tempfile.TemporaryDirectory() as t:
    root=pathlib.Path(t);models=root/'models';models.mkdir();part=models/(sha+'.gguf.part');part.write_bytes(payload[:1000]);
    with patch('urllib.request.build_opener',return_value=Opener(1000)):model=J['fetch_model'](models,m,stop)
    assert model.read_bytes()==payload and not part.exists()
    with patch('urllib.request.build_opener',side_effect=AssertionError('offline')):assert J['fetch_model'](models,m,stop)==model
    model.unlink();part.write_bytes(b'x'*size);fail(lambda:J['fetch_model'](models,m,stop));assert not part.exists();model.write_bytes(payload)
    print('[PASS] actual GGUF resumed bytes, SHA, magic, offline reuse (mock HTTPS)')
    rid='linux-x64';_,pin=L['ASSETS'][rid];runtime=root/'runtime';stage=runtime/pin;stage.mkdir(parents=True);exe=stage/'llama-server';pidfile=stage.parent/'pid';countfile=stage.parent/'calls'
    exe.write_text(f'''#!{sys.executable}
import json,sys,os,time,pathlib
from http.server import BaseHTTPRequestHandler,HTTPServer
args=sys.argv[1:];assert args[args.index('--host')+1]=='127.0.0.1' and args[args.index('-ngl')+1]=='0' and '--no-context-shift' in args
key=args[args.index('--api-key')+1];assert len(key)==64;assert not any(k.startswith(('HF_','LLAMA_')) for k in os.environ)
assert pathlib.Path(args[args.index('-m')+1]).read_bytes().startswith(b'GGUF')
pathlib.Path({str(pidfile)!r}).write_text(str(os.getpid()))
class H(BaseHTTPRequestHandler):
 def respond(self,obj):
  b=json.dumps(obj).encode();self.send_response(200);self.send_header('Content-Length',str(len(b)));self.end_headers();self.wfile.write(b)
 def auth(self):assert self.headers['Authorization']=='Bearer '+key
 def do_GET(self):self.auth();assert self.path=='/health';self.respond({{'status':'ok'}})
 def do_POST(self):
  self.auth();d=json.loads(self.rfile.read(int(self.headers['Content-Length'])))
  if self.path=='/apply-template':self.respond({{'prompt':d['messages'][1]['content']}})
  elif self.path=='/tokenize':self.respond({{'tokens':[1]*(17000 if d['content']=='overflow' else 5)}})
  elif self.path=='/v1/chat/completions':
   assert d['model']=='avs' and d['stream'] is False and d['chat_template_kwargs']['enable_thinking'] is False
   with open({str(countfile)!r},'a') as f:f.write('one\\n')
   x=d['messages'][1]['content']
   if x=='cancel':time.sleep(60)
   self.respond({{'choices':[{{'message':{{'content':'A: 日本語'}},'finish_reason':'length' if x=='truncated' else 'stop'}}]}})
  else:raise AssertionError(self.path)
HTTPServer(('127.0.0.1',int(args[args.index('--port')+1])),H).serve_forever()
''');exe.chmod(0o700);(stage/'.avs-receipt.json').write_text(json.dumps({'archive_sha256':pin,'server':exe.name,'files':{exe.name:L['digest'](exe)}}))
    job=root/'setup';job.mkdir();(runtime/'llm-pending.json').write_text(json.dumps(m))
    # Pending descriptor permits offline resume without re-resolving a moving repo.
    J['run'](runtime,rid,models,job,'setup',stop);assert not (runtime/'llm-pending.json').exists() and json.loads((runtime/'llm-model.json').read_text())==m
    def request(name,text):
        j=root/name;j.mkdir();(j/'request.json').write_text(json.dumps({'messages':[{'role':'system','content':'test'},{'role':'user','content':text}],'max_tokens':1024}));return j
    j=request('draft','draft');J['run'](runtime,rid,models,j,'generate',stop);assert json.loads((j/'result.json').read_text())['choices'][0]['message']['content']=='A: 日本語'
    assert len(countfile.read_text().splitlines())==2
    print('[PASS] actual model setup + authenticated owned loopback text generation (fixture server/GGUF)')
    for name in ['overflow','truncated']:
        j=request(name,name);fail(lambda:J['run'](runtime,rid,models,j,'generate',stop));assert not (j/'result.json').exists()
    assert len(countfile.read_text().splitlines())==3 # context overflow does not generate; truncated not retried
    j=request('cancel','cancel');errors=[]
    def worker():
        try:J['run'](runtime,rid,models,j,'generate',stop)
        except Exception as e:errors.append(str(e))
    thr=threading.Thread(target=worker);thr.start();deadline=time.monotonic()+10
    while len(countfile.read_text().splitlines())<4 and time.monotonic()<deadline:time.sleep(.02)
    assert len(countfile.read_text().splitlines())==4;pid=int(pidfile.read_text());stop.set();thr.join(10);assert not thr.is_alive() and errors and not (j/'result.json').exists()
    try:os.kill(pid,0)
    except ProcessLookupError:pass
    else:raise AssertionError('owned server still alive')
    stop.clear();model.write_bytes(b'tampered');fail(lambda:J['run'](runtime,rid,models,request('tamper','x'),'generate',stop));assert len(countfile.read_text().splitlines())==4
    print('[PASS] context budget, truncated response rejection, no repeat, cancellation kills owned server, tamper refusal')
lib=ROOT/'Flutter/lib';ai=(lib/'ai_production.dart').read_text();ui=(lib/'ai_docks.dart').read_text();settings=(lib/'environment_setup.dart').read_text()
assert all(x in ai for x in ('_llama?.cancel()','worker.complete(body','draft=parseDraft(completionText(raw)','parseTransformPatch(completionText(raw))','worker.vision457(image.png','if(!visionDesktopAvailable457)throw UnsupportedError'))
assert 'setupLlamaModel(context)' in ui and 'setupLlamaModel(context)' in settings and 'llama_job.py' in (ROOT/'Flutter/pubspec.yaml').read_text()
assert 'client.request(llmEndpoint' not in ai
print('[PASS] settings and feature-resume wiring; external LLM transport not restored (static)')
