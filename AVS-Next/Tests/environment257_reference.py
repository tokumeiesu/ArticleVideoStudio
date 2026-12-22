"""Actual 257 model provisioning + CLI supervisor with fixture model/CLI.
No real Whisper model or network download is performed.
"""
import hashlib, io, json, os, pathlib, runpy, sys, tempfile, threading, time, wave
from unittest.mock import patch
ROOT=pathlib.Path(__file__).resolve().parents[1];env=ROOT/'Flutter/assets/environment'
W=runpy.run_path(str(env/'whisper_job.py'));M=W['M']
original=W['MODELS'].copy();legacy=ROOT.parent/'Source/Common/StudioLocalSpeechR104.cs'
if legacy.exists():
    for size,sha in original.values():assert str(size) in legacy.read_text() and sha in legacy.read_text()
assert W['REV']=='80da2d8bfee42b0e836fc3a9890373e5defc00a6'
print('[PASS] exact Foundation Whisper tiny/base identity pins')
class Response(io.BytesIO):
    def __init__(self,body,status,headers):super().__init__(body);self.status=status;self.headers=headers
class Opener:
    def __init__(self,body,status,headers,expected):self.body=body;self.status=status;self.headers=headers;self.expected=expected
    def open(self,req,timeout):assert req.get_header('Range')==self.expected;assert req.full_url.startswith('https://huggingface.co/ggerganov/whisper.cpp/resolve/');return Response(self.body,self.status,self.headers)
def fail(fn):
    try:fn()
    except (ValueError,RuntimeError,IOError,TimeoutError):return
    raise AssertionError('Unexpected success')
with tempfile.TemporaryDirectory() as t:
    root=pathlib.Path(t);models=root/'models';models.mkdir();payload=b'model fixture'+bytes(range(251))*100
    sha=hashlib.sha256(payload).hexdigest();W['MODELS']['tiny']=(len(payload),sha);stop=threading.Event()
    part=models/(sha+'.bin.part');part.write_bytes(payload[:1000]);size=len(payload)
    with patch('urllib.request.build_opener',return_value=Opener(payload[1000:],206,{'Content-Range':f'bytes 1000-{size-1}/{size}','Content-Length':str(size-1000)},'bytes=1000-')):
        model=W['fetch_model'](models,'tiny',stop)
    assert model.read_bytes()==payload and not part.exists()
    with patch('urllib.request.build_opener',side_effect=AssertionError('offline expected')):assert W['fetch_model'](models,'tiny',stop)==model
    model.unlink();part.write_bytes(payload[:1000]);
    with patch('urllib.request.build_opener',return_value=Opener(payload[999:],206,{'Content-Range':f'bytes 999-{size-1}/{size}'},'bytes=1000-')):fail(lambda:W['fetch_model'](models,'tiny',stop))
    assert part.read_bytes()==payload[:1000];part.write_bytes(b'x'*size);fail(lambda:W['fetch_model'](models,'tiny',stop));assert not part.exists()
    part.write_bytes(payload);stop.set();fail(lambda:W['fetch_model'](models,'tiny',stop));stop.clear();assert W['fetch_model'](models,'tiny',stop)==model
    print('[PASS] actual fixed model download: resumed bytes, offline reuse, invalid range, wrong digest, cancel and retry (mock HTTPS response)')
    runtime=root/'runtime';runtime.mkdir();stage=root/'stage';stage.mkdir();exe=stage/'whisper-cli';commit='2eeeba56e9edd762b4b38467bab96c2517163158'
    (stage/'source-commit.txt').write_text(commit)
    exe.write_text(f'''#!{sys.executable}
import json,sys,pathlib,wave,time,os
args=sys.argv[1:]; assert '-ng' in args and '-oj' in args and args[args.index('-l')+1]=='auto'
model=pathlib.Path(args[args.index('-m')+1]);assert model.read_bytes().startswith(b'model fixture')
source=pathlib.Path(args[args.index('-f')+1]);prefix=pathlib.Path(args[args.index('-of')+1]);
with wave.open(str(source),'rb') as w:assert w.getframerate()==16000 and w.getnchannels()==1
if source.parent.name=='cancel':
 (source.parent/'pid').write_text(str(os.getpid()));time.sleep(60)
rows=[] if source.name=='probe.wav' else [{{'text':' 日本語 --> ','offsets':{{'from':0,'to':500}}}},{{'text':' second ','offsets':{{'from':500,'to':1000}}}}]
prefix.with_suffix('.json').write_text(json.dumps({{'transcription':rows}}),encoding='utf8')
''');exe.chmod(0o700);M['publish'](stage,runtime/M['WHISPER_TAG'],commit,exe)
    job=root/'setup';job.mkdir();W['run'](runtime,'linux-x64',models,'tiny',job,'setup',stop)
    def audio(name):
        job=root/name;job.mkdir()
        with wave.open(str(job/'audio.wav'),'wb') as w:w.setparams((1,2,16000,0,'NONE','not compressed'));w.writeframes(bytes(32000))
        return job
    job=audio('real');W['run'](runtime,'linux-x64',models,'tiny',job,'transcribe',stop)
    result=json.loads((job/'transcript.json').read_text());assert result=={'segments':[{'start':0,'end':.5,'text':'日本語 →'},{'start':.5,'end':1,'text':'second'}]}
    print('[PASS] actual managed Whisper setup probe + timed transcription and sanitization (fixture CLI/model)')
    job=audio('cancel');errors=[]
    def worker():
        try:W['run'](runtime,'linux-x64',models,'tiny',job,'transcribe',stop)
        except Exception as e:errors.append(str(e))
    thread=threading.Thread(target=worker);thread.start();deadline=time.monotonic()+10
    while not (job/'pid').exists() and time.monotonic()<deadline:time.sleep(.02)
    assert (job/'pid').exists();pid=int((job/'pid').read_text());stop.set();thread.join(10);assert not thread.is_alive() and errors and not (job/'transcript.json').exists()
    if os.name!='nt':
        try:os.kill(pid,0)
        except ProcessLookupError:pass
        else:raise AssertionError('CLI child alive after cancel')
    stop.clear();model.write_bytes(b'tampered');fail(lambda:W['run'](runtime,'linux-x64',models,'tiny',audio('tamper'),'transcribe',stop));print('[PASS] Whisper subprocess cancellation and model tamper rejection')
for rows in [[{'text':'bad','offsets':{'from':0,'to':1011}}],[{'text':'bad','offsets':{'from':0,'to':2000}}],[{'text':'x','offsets':{'from':0,'to':600}},{'text':'y','offsets':{'from':500,'to':900}}]]:fail(lambda:W['parse_result'](json.dumps({'transcription':rows}),16000))
print('[PASS] invalid/out-of-range/overlapping ASR times rejected')
lib=ROOT/'Flutter/lib';s=(lib/'speech_production.dart').read_text();ui=(lib/'speech_docks.dart').read_text();core=(ROOT/'Core/avs_core/src/lib.rs').read_text();settings=(lib/'environment_setup.dart').read_text();ai=(lib/'ai_production.dart').read_text();dock=(lib/'generation_docks.dart').read_text()
assert all(x in s for x in ("_teto.execute('voices')","_teto.execute('synthesize'",'重音テト（話し声風）','_teto.cancel()')) and 'setupTetoSpeech(context)' in ui and '|"重音テト（話し声風）"' in core
assert 'setupWhisperModel(context)' in settings and 'setupWhisperModel(context)' in dock and 'transcribe:true' in dock and 'worker.transcribe(dir)' in ai and '_whisper?.cancel()' in ai and 'whisper_job.py' in (ROOT/'Flutter/pubspec.yaml').read_text()
print('[PASS] common GUI feature-resume, actual model/worker assets, speech Core allowlist, ASR candidate wiring (static)')
