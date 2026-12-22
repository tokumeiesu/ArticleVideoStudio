"""Desktop Teto speech-like installation probe, port of Prepare/Test341.
Uses the exact legacy prosody worker and the installed, sealed OpenUtau bundle.
No real speech is claimed until a non-silent PCM result passes verification.
"""
import json, os, pathlib, re, runpy, subprocess, sys, threading, time, tempfile, wave, math
P=pathlib.Path(__file__).resolve().parent
A=runpy.run_path(str(P/'environment/aivis_install.py'))
V=runpy.run_path(str(P/'environment/voice_run.py'))
O=runpy.run_path(str(P/'MidiR129a/openutau.py'))
TETO='https://kasaneteto.jp/assets/download/utau/TETO-OUset240323.zip'
TERMS='https://kasaneteto.jp/guideline/voice.html'
COMMIT='a60ca5830b9064556157245d4bf8f5920d93e5f8'

def verified(voice,ou,rid):
    target,manifest=V['installed'](voice)
    base=json.loads((ou/'receipt.json').read_text(encoding='utf8'))
    r=json.loads((ou/'teto-receipt.json').read_text(encoding='utf8'))
    sha=r['manifestSha256'];base_sha=base['manifestSha256']
    if base['commit']!=COMMIT or base['rid']!=rid or not re.fullmatch('[0-9a-f]{64}',base_sha) or not re.fullmatch('[0-9a-f]{64}',sha) or r['baseManifestSha256']!=base_sha or r['source']!=TETO or r['license']!=TERMS:raise ValueError('Teto setup receipt mismatch')
    O['verify'](ou/'openutau',base_sha)
    bundle=ou/'openutau-voices'/sha/'bundle';O['verify'](bundle,sha)
    return target,manifest,bundle,sha

def child(voice,ou,rid,job):
    target,manifest,bundle,sha=verified(voice,ou,rid)
    home=job/'home';home.mkdir()
    env={k:v for k,v in os.environ.items() if k.upper() in ('SYSTEMROOT','WINDIR','LANG','LC_ALL')}
    env.update({k:str(home) for k in ('HOME','USERPROFILE','LOCALAPPDATA','APPDATA','TEMP','TMP','TMPDIR')});env['PATH']=str(pathlib.Path(sys.executable).parent)+os.pathsep+(env.get('SYSTEMROOT','C:/Windows')+'/System32' if os.name=='nt' else '/usr/bin:/bin')
    os.environ.clear();os.environ.update(env)
    sys.path.insert(0,str(target/'site'))
    worker=P/'PythonVoiceR117/teto_speech.py'
    sys.argv=[str(worker),str(target),V['M']['digest'](manifest),str(bundle),sha,str(job)]
    runpy.run_path(str(worker),run_name='__main__')

def identity(manifest,sha):
    return {'schema':1,'voiceManifestSha256':V['M']['digest'](manifest),'bundleManifestSha256':sha,'workerSha256':V['M']['digest'](P/'PythonVoiceR117/teto_speech.py'),'openutauWorkerSha256':V['M']['digest'](P/'MidiR129a/openutau.py')}

def require_probe(ou,manifest,sha):
    receipt=ou/'teto-speech-receipt.json'
    if receipt.is_symlink() or receipt.stat().st_size>65536:raise ValueError('Teto probe receipt invalid')
    data=json.loads(receipt.read_text(encoding='utf8'))
    if any(data.get(k)!=v for k,v in identity(manifest,sha).items()):raise ValueError('Teto probe outdated; run setup verification')

def request(job):
    path=job/'request.json'
    if path.stat().st_size>8192:raise ValueError('Teto request size')
    d=json.loads(path.read_text(encoding='utf8'))
    if set(d)!={'text','speed','volume'}:raise ValueError('Teto request fields')
    if not isinstance(d['text'],str) or not d['text'].strip() or len(d['text'].encode('utf8'))>1024 or any(ord(c)<32 for c in d['text']):raise ValueError('Teto text limit: 1024 UTF-8 bytes per utterance')
    for k,lo,hi in [('speed',.5,2),('volume',0,2)]:
        v=d[k]
        if type(v) not in (int,float) or not math.isfinite(v) or not lo<=v<=hi:raise ValueError('Teto '+k)
    return dict(d,pitch=0,intonation=1)

def run(voice,ou,rid,job,stdin=None,mode='probe'):
    target,manifest,bundle,sha=verified(voice,ou,rid)
    if mode not in ('probe','voices','synthesize'):raise ValueError('Teto operation')
    if mode!='probe':require_probe(ou,manifest,sha)
    if mode=='voices':
        (job/'voices.json').write_text(json.dumps([{'name':'重音テト','styles':[{'id':0,'name':'話し声風','type':'talk'}]}],ensure_ascii=False),encoding='utf8');return
    runpy.run_path(str(P/'environment/inference_budget.py'))['guard_teto'](target,bundle)
    params=request(job) if mode=='synthesize' else {'text':'こんにちは。','speed':1,'pitch':0,'intonation':1,'volume':1}
    (job/'input.json').write_text(json.dumps(params,ensure_ascii=False),encoding='utf8')
    stop=threading.Event();stdin=sys.stdin.buffer.raw if stdin is None else stdin
    def watch():
        try:stdin.read(1)
        finally:stop.set()
    threading.Thread(target=watch,daemon=True).start()
    proc=subprocess.Popen([sys.executable,'-I','-S','-B','-u',str(__file__),'--child',str(voice),str(ou),rid,str(job)],cwd=job,stdin=subprocess.DEVNULL,**({'creationflags':subprocess.CREATE_NEW_PROCESS_GROUP} if os.name=='nt' else {'start_new_session':True}))
    try:
        deadline=time.monotonic()+1800
        while proc.poll() is None:
            if stop.wait(.1):raise RuntimeError('Teto probe cancelled')
            if time.monotonic()>deadline:raise TimeoutError('Teto probe timeout')
        if stop.is_set() or proc.returncode!=0:raise RuntimeError('Teto probe failed: '+str(proc.returncode))
        raw=O['wav_info'](job/'render/singing.wav');result=json.loads((job/'render/receipt.json').read_text(encoding='utf8'))
        if result['bundleManifestSha256']!=sha or result['wav']!=raw:raise ValueError('Teto render receipt mismatch')
        with wave.open(str(job/'speech.wav'),'rb') as w:
            if (w.getnchannels(),w.getsampwidth(),w.getframerate(),w.getnframes())!=(2,2,44100,raw['frames']):raise ValueError('Teto speech PCM mismatch')
            count=0
            while chunk:=w.readframes(8192):count+=len(chunk)
            if count!=raw['frames']*4:raise ValueError('Teto truncated speech PCM')
        # Recheck sealed runtimes before publishing. Only the fixed probe updates readiness.
        verified(voice,ou,rid)
        if mode=='synthesize':
            require_probe(ou,manifest,sha);return
        wav=O['wav_info'](job/'speech.wav');receipt=dict(identity(manifest,sha),wav=wav)
        with tempfile.NamedTemporaryFile(mode='w',encoding='utf8',dir=ou,prefix='.teto-speech-',delete=False) as f:
            tmp=pathlib.Path(f.name);json.dump(receipt,f)
        try:tmp.replace(ou/'teto-speech-receipt.json')
        finally:tmp.unlink(missing_ok=True)
        print('Teto speech-like PCM probe succeeded',flush=True)
    finally:A['kill_owned'](proc)
if __name__=='__main__':
    is_child=sys.argv[1]=='--child';args=sys.argv[2:] if is_child else sys.argv[1:]
    roots=(pathlib.Path(args[0]).resolve(),pathlib.Path(args[1]).resolve(),args[2],pathlib.Path(args[3]).resolve())
    if is_child:child(*roots)
    else:run(*roots,mode=args[4] if len(args)==5 else 'probe')
