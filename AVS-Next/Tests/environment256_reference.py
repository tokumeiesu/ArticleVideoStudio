"""Execute actual Aivis production worker with an HTTP fixture, not real Aivis.
Use original release pin only to exercise local receipt verification; no download.
"""
import json, pathlib, runpy, subprocess, sys, tempfile, time, wave, os, select, shutil
ROOT=pathlib.Path(__file__).resolve().parents[1];ASSETS=ROOT/'Flutter/assets/environment'
a=runpy.run_path(str(ASSETS/'aivis_install.py'));w=runpy.run_path(str(ASSETS/'aivis_run.py'));rid='linux-x64';platform,pin=a['RIDS'][rid]
fixture=f'''#!{sys.executable}
import argparse,json,io,wave,os,time,pathlib,urllib.parse,math,struct
from http.server import BaseHTTPRequestHandler,HTTPServer
p=argparse.ArgumentParser();p.add_argument('--host');p.add_argument('--port',type=int);p.add_argument('--no-use_gpu',action='store_true');args=p.parse_args()
home=pathlib.Path(os.environ['XDG_DATA_HOME']);home.mkdir(exist_ok=True)
with (home/'pids').open('a') as f:f.write(str(os.getpid())+'\\n')
class Handler(BaseHTTPRequestHandler):
 def send(self,data):
  self.send_response(200);self.send_header('Content-Length',str(len(data)));self.end_headers();self.wfile.write(data)
 def do_GET(self):self.send(json.dumps([{{'name':'fixture','styles':[{{'name':'talk','id':7,'type':'talk'}},{{'name':'song','id':8,'type':'sing'}}]}}]).encode())
 def do_POST(self):
  if self.path.startswith('/audio_query?'):
   q=urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query);assert q['speaker']==['7'];text=q['text'][0]
   with (home/'queries').open('a',encoding='utf8') as f:f.write(text+'\\n')
   if text=='wait':(home/'waiting').touch();time.sleep(120)
   self.send(b'{{}}');return
  query=json.loads(self.rfile.read(int(self.headers['Content-Length'])));assert query['outputSamplingRate']==24000 and query['outputStereo']==False
  b=io.BytesIO()
  if query['speedScale']==1 and query['volumeScale']==1:
   pcm=b''.join(struct.pack('<h',round(9000*math.sin(2*math.pi*220*i/24000))) for i in range(12000))
  else:
   assert query['speedScale']==1.25 and query['volumeScale']==.75;pcm=b'\\x01\\x00'*240
  with wave.open(b,'wb') as out:out.setparams((1,2,24000,0,'NONE','not compressed'));out.writeframes(pcm)
  self.send(b.getvalue())
HTTPServer((args.host,args.port),Handler).serve_forever()
'''
with tempfile.TemporaryDirectory() as td:
    t=pathlib.Path(td);root=t/'runtime';target=root/a['TAG'];target.mkdir(parents=True);job=t/'job';job.mkdir()
    exe=target/'run';exe.write_text(fixture);exe.chmod(0o700)
    plan=[[f'AivisSpeech-Engine-{platform}-{a["TAG"]}.7z.001',pin,32]]
    (target/'.avs-receipt.json').write_text(json.dumps({'identity':a['validate_plan'](rid,plan),'volumes':plan,'entry':'run','files':a['inventory'](target)}))
    scripts=t/'scripts';scripts.mkdir()
    for n in ('llama_install.py','runtime_install.py','aivis_install.py','aivis_run.py','inference_budget.py'):shutil.copyfile(ASSETS/n,scripts/n)
    shutil.copyfile(ROOT/'Flutter/assets/embedded_python/aivis_score296.py',scripts/'aivis_score296.py')
    # This is a tiny synthetic HTTP engine, not real model admission. Inject
    # a deterministic host budget into the isolated fixture only. The real
    # guard and low-RAM rejection are tested by environment284_speech_memory.
    with (scripts/'inference_budget.py').open('a') as f:f.write('\ndef available_memory(): return 8*1024**3\n')
    def start():return subprocess.Popen([sys.executable,'-I','-S','-B','-u',str(scripts/'aivis_run.py'),str(root),rid,str(job)],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,bufsize=0)
    def send(p,req):p.stdin.write(json.dumps(req,ensure_ascii=False).encode()+b'\n');p.stdin.flush()
    def read(p,expected="OK "):
        assert select.select([p.stdout],[],[],15)[0], 'worker response timeout'
        line=p.stdout.readline().decode().strip();assert line.startswith(expected), (line,p.poll(),p.stderr.read().decode() if p.poll() is not None else '');return line
    def pid_dead(pid):
        try:os.kill(pid,0)
        except ProcessLookupError:return True
        return False
    p=start()
    try:
        send(p,{'mode':'voices'});assert read(p)=='OK voices.json';assert json.loads((job/'voices.json').read_text())[0]['styles'][0]['id']==7
        req={'mode':'synthesize','style':7,'text':'日本語の会話','speed':1.25,'volume':.75}
        for text in ('日本語の会話','二つ目の発話','三つ目'):
            send(p,dict(req,text=text));assert read(p)=='OK dialogue.wav'
            with wave.open(str(job/'dialogue.wav')) as f:assert f.getnframes()==240 and f.readframes(240)==b'\x01\x00'*240
        for midi in (69,72):
            send(p,dict(mode='score_note',style=7,text='あ',speed=1,volume=1,midi=midi,intensity=80,frames=12000));assert read(p)=='OK dialogue.wav'
            with wave.open(str(job/'dialogue.wav')) as f:assert f.getnframes()==12000 and f.getframerate()==24000;pcm=f.readframes(12000)
            import struct
            x=struct.unpack('<12000h',pcm);hz=sum(x[i-1]<=0<x[i] for i in range(1000,11000))*2.4;assert abs(hz-440*2**((midi-69)/12))<10,(midi,hz)
        assert (root/'userdata/queries').read_text(encoding='utf8').splitlines().count('あ')==1, 'same raw lyric should synthesize once'
        # Normal speech ends the score-cache scope.
        send(p,dict(req,text='会話へ戻る'));assert read(p)=='OK dialogue.wav'
        send(p,dict(mode='score_note',style=7,text='あ',speed=1,volume=1,midi=69,intensity=80,frames=12000));assert read(p)=='OK dialogue.wav'
        assert (root/'userdata/queries').read_text(encoding='utf8').splitlines().count('あ')==2
        print('[PASS] score source cache reused across pitch change and cleared by normal speech')
        pids=(root/'userdata/pids').read_text().splitlines();assert len(pids)==1
        p.stdin.close();assert p.wait(timeout=10)==0;assert pid_dead(int(pids[0]))
        print('[PASS] actual managed Aivis production worker: one engine, catalogue and three Japanese utterances and two corrected score notes, speed/volume, validated PCM, clean shutdown')
    finally:
        if p.poll() is None:p.kill();p.wait()
    p=start()
    try:
        notes=[dict(start=0,length=480,midi=69,intensity=80,text='あ'),dict(start=720,length=480,midi=72,intensity=80,text='い'),dict(start=1200,length=480,midi=69,intensity=80,text='あ')]
        send(p,dict(mode='score_batch604',style=7,notes=notes,ticks=1800))
        pieces=[]
        for i,n in enumerate(notes):
            assert read(p,'NOTE604 ')==f'NOTE604 {i}'
            piece=(job/f'note604-{i}.pcm').read_bytes();assert len(piece)==n['length']*50 and any(piece);pieces.append(piece)
        assert read(p)=='OK dialogue.wav'
        with wave.open(str(job/'dialogue.wav')) as f:assert f.getnframes()==1800*25;pcm=f.readframes(f.getnframes())
        for n,piece in zip(notes,pieces):assert pcm[n['start']*50:(n['start']+n['length'])*50]==piece
        assert pieces[0]==pieces[2] and pcm[480*50:720*50]==bytes(240*50) and pcm[1680*50:]==bytes(120*50)
        pid=int((root/'userdata/pids').read_text().splitlines()[-1]);p.stdin.close();assert p.wait(timeout=10)==0;assert pid_dead(pid)
        print('[PASS] Aivis actual IPC batch: three progressively published notes, rest preservation, cache reuse, final PCM, owned process shutdown')
    finally:
        if p.poll() is None:p.kill();p.wait()
    p=start()
    try:
        send(p,{'mode':'voices'});read(p);send(p,dict(req,text='wait'))
        until=time.monotonic()+10
        while not (root/'userdata/waiting').exists() and time.monotonic()<until:time.sleep(.05)
        assert (root/'userdata/waiting').exists();pid=int((root/'userdata/pids').read_text().splitlines()[-1]);p.stdin.close();p.wait(timeout=10);assert pid_dead(pid)
        print('[PASS] actual worker stdin cancellation while engine HTTP request is blocked; child process gone')
    finally:
        if p.poll() is None:p.kill();p.wait()
    # Unknown style cannot issue synthesis and bad installation cannot start.
    p=start()
    try:
        send(p,{'mode':'voices'});read(p);send(p,dict(req,style=8));assert p.wait(timeout=10)!=0;assert 'Uninstalled talk style' in p.stderr.read().decode();assert pid_dead(int((root/'userdata/pids').read_text().splitlines()[-1]))
    finally:
        if p.poll() is None:p.kill();p.wait()
    count=len((root/'userdata/pids').read_text().splitlines());exe.write_text(fixture+'\n# modified')
    p=start()
    try:
        send(p,{'mode':'voices'});assert p.wait(timeout=10)!=0;assert 'integrity mismatch' in p.stderr.read().decode();assert len((root/'userdata/pids').read_text().splitlines())==count
    finally:
        if p.poll() is None:p.kill();p.wait()
    print('[PASS] unknown singing-only style and modified runtime rejected before synthesis/startup')
for raw in [b'{"mode":"voices","endpoint":"http://example.org"}',b'[]',b'{"mode":"synthesize","style":7,"text":"a","speed":NaN,"volume":1}',b'{"mode":"synthesize","style":true,"text":"a","speed":1,"volume":1}']:
    try:w['request'](raw)
    except ValueError:pass
    else:raise AssertionError('Invalid request accepted')
print('[PASS] strict IPC request schema rejects endpoint, invalid shape, NaN and bool style')
lib=ROOT/'Flutter/lib';prod=(lib/'speech_production.dart').read_text();dock=(lib/'speech_docks.dart').read_text();settings=(lib/'environment_setup.dart').read_text()
assert "_aivis.execute('voices')" in prod and "_aivis.execute('synthesize'" in prod and 'await client.close()' in prod and 'convert_opus' in prod
assert 'setupAivisRuntime(context)' in dock and 'setupAivisRuntime(context)' in settings
assert 'aivis_run.py' in (ROOT/'Flutter/pubspec.yaml').read_text() and 'python-path.json' in (lib/'environment_aivis.dart').read_text()
print('[PASS] Flutter production/settings wiring and asset registration (static)')
