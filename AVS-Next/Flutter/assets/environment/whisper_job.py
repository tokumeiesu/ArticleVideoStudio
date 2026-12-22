"""Port of StudioLocalSpeechR104 and StudioOfficialSpeechR141ifix7.
Fixed multilingual models, SHA-256/resume and AVS-owned CPU CLI. No endpoint.
"""
import json, pathlib, re, runpy, subprocess, sys, tempfile, threading, time, urllib.request, urllib.error, urllib.parse, wave, os, secrets, http.client
HERE=pathlib.Path(__file__).resolve().parent
M=runpy.run_path(str(HERE/'runtime_install.py'))
A=runpy.run_path(str(HERE/'aivis_install.py'))
REV='80da2d8bfee42b0e836fc3a9890373e5defc00a6'
MODELS={'tiny':(77691713,'be07e048e1e599ad46341c8d2a135645097a538221678b7acdd1b1919c6e1b21'),'base':(147951465,'60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe')}
HOSTS={'huggingface.co','cdn-lfs-us-1.hf.co','cdn-lfs-eu-1.hf.co','us.aws.cdn.hf.co','us.gcp.cdn.hf.co','cas-bridge.xethub.hf.co','cas-bridge.xethub-eu.hf.co'}
class ModelRedirect(urllib.request.HTTPRedirectHandler):
    def __init__(self,url):self.path=urllib.parse.urlsplit(url).path
    def redirect_request(self,req,fp,code,msg,headers,newurl):
        p=urllib.parse.urlsplit(newurl)
        if p.scheme!='https' or p.hostname not in HOSTS or p.port not in (None,443) or p.username is not None or p.password is not None or (p.hostname=='huggingface.co' and p.path!=self.path):raise ValueError('Model redirect rejected')
        return super().redirect_request(req,fp,code,msg,headers,newurl)

def model_path(root,name):return root/(MODELS[name][1]+'.bin')
def check_model(root,name):
    p=model_path(root,name);size,sha=MODELS[name]
    if p.is_symlink() or not p.is_file() or p.stat().st_size!=size or M['digest'](p)!=sha:raise ValueError('Whisper model integrity mismatch; recheck in Settings')
    return p

class IncompleteWhisperDownload(OSError):pass

def _fetch_model_once(root,name,stop):
    root.mkdir(parents=True,exist_ok=True);p=model_path(root,name);size,sha=MODELS[name]
    if stop.is_set():raise RuntimeError('Model download cancelled')
    if p.is_symlink() or (p.exists() and not p.is_file()):raise ValueError('Unsafe Whisper target')
    if p.exists():
        try:return check_model(root,name)
        except ValueError:print('Repair corrupt Whisper; retaining previous file until verified replacement',flush=True)
    part=p.with_suffix('.bin.part')
    if part.is_symlink() or part.exists() and not part.is_file():raise ValueError('Invalid model partial')
    offset=part.stat().st_size if part.exists() else 0
    if offset>size:part.unlink();offset=0
    if offset<size:
        url=f'https://huggingface.co/ggerganov/whisper.cpp/resolve/{REV}/ggml-{name}.bin'
        req=urllib.request.Request(url,headers={'User-Agent':'AVS-Next','Accept-Encoding':'identity',**({'Range':f'bytes={offset}-'} if offset else {})})
        try:r=urllib.request.build_opener(ModelRedirect(url)).open(req,timeout=30)
        except urllib.error.HTTPError as e:
            if e.code==416 and offset:part.unlink(missing_ok=True)
            raise
        with r:
            if r.status==206:
                if r.headers.get('Content-Range')!=f'bytes {offset}-{size-1}/{size}':raise ValueError('Model resume range mismatch')
            elif r.status==200:offset=0
            else:raise ValueError('Model HTTP status')
            if int(r.headers.get('Content-Length',size-offset))!=size-offset:raise ValueError('Model response size mismatch')
            with part.open('ab' if offset else 'wb') as f:
                n=offset;last=-1
                while True:
                    if stop.is_set():raise RuntimeError('Model download cancelled')
                    b=r.read(1024*1024)
                    if not b:break
                    n+=len(b)
                    if n>size:raise ValueError('Model too large')
                    f.write(b);pct=n*100//size
                    if pct!=last:print(f'Download {pct}%',flush=True);last=pct
            if n!=size:raise IncompleteWhisperDownload('Incomplete model download; retry to resume')
    if stop.is_set():raise RuntimeError('Model download cancelled')
    if part.stat().st_size!=size or M['digest'](part)!=sha:part.unlink(missing_ok=True);raise ValueError('Model SHA-256 mismatch')
    if stop.is_set():raise RuntimeError('Model download cancelled')
    backup=None
    if p.is_symlink() or (p.exists() and not p.is_file()):raise ValueError('Unsafe Whisper target')
    if p.exists():
        backup=p.with_name(p.name+'.corrupt-'+secrets.token_hex(8));p.rename(backup)
    try:part.replace(p)
    except OSError:
        if backup is not None and not p.exists():backup.rename(p)
        raise
    return p

def transient_download(error):
    # Foundation StudioSetupRecovery445 and Next304 fixed GGUF recovery.
    if isinstance(error,urllib.error.HTTPError):return error.code in (408,429) or 500<=error.code<=599
    if isinstance(error,urllib.error.URLError):return isinstance(error.reason,(TimeoutError,ConnectionError))
    return isinstance(error,(TimeoutError,ConnectionError,IncompleteWhisperDownload,http.client.IncompleteRead))

def fetch_model(root,name,stop):
    for attempt in range(3):
        if stop.is_set():raise RuntimeError('Model download cancelled')
        try:return _fetch_model_once(root,name,stop)
        except (OSError,http.client.IncompleteRead) as error:
            if stop.is_set():raise RuntimeError('Model download cancelled') from error
            if attempt==2 or not transient_download(error):raise
            print(f'Retry model download {attempt+1}/2',flush=True)
            if stop.wait(2*(attempt+1)):raise RuntimeError('Model download cancelled') from error

def runtime(root,rid):
    if rid not in M['VOICE_RIDS']:raise ValueError('Unsupported Whisper target')
    target=root/M['WHISPER_TAG']
    if target.is_symlink():raise ValueError('Runtime link')
    if rid=='win-x64':return M['verify'](target,M['WHISPER_SHA'],'whisper-cli.exe')
    commit=(target/'source-commit.txt').read_text().strip()
    if commit!=M['WHISPER_COMMIT']:raise ValueError('Whisper source identity')
    return M['verify'](target,commit,'whisper-cli')

def parse_result(raw,frames):
    rows=json.loads(raw)['transcription']
    if not isinstance(rows,list) or len(rows)>5000:raise ValueError('Whisper segment count')
    out=[];prior=0;chars=0;trimmed=0;discarded=0;duration=frames/16000
    padded=((frames+159)//160)*10+30000
    for row in rows:
        text=row['text']
        if not isinstance(text,str):raise ValueError('Whisper text format')
        text=''.join(' ' if ord(c)<32 else c for c in text).strip().replace('-->','→').replace('<','＜').replace('>','＞')
        if not text:continue
        a,b=row['offsets']['from'],row['offsets']['to']
        if type(a) is not int or type(b) is not int or a<prior or b<=a or a%10 or b%10 or b>padded:raise ValueError('Whisper timestamp mismatch')
        prior=b;chars+=len(text)
        if len(text)>4000 or chars>60000:raise ValueError('Whisper transcript size')
        if a*16>=frames:
            discarded+=1;continue
        if len(out)>=1000:raise ValueError('Whisper transcript size')
        trimmed+=int(b*16>frames)
        out.append(dict(start=a/1000,end=min(duration,b/1000),text=text))
    return {'segments':out,'tail_trimmed':trimmed,'tail_discarded':discarded}

def transcribe(exe,model,wav,job,stop,language="auto"):
    if language not in ("auto","ja","en","zh","ko","fr","es","de"):raise ValueError("Invalid Whisper language")
    with wave.open(str(wav),'rb') as w:
        frames=w.getnframes()
        if (w.getnchannels(),w.getsampwidth(),w.getframerate(),w.getcomptype())!=(1,2,16000,'NONE') or not 1600<=frames<=16000*600:raise ValueError('Whisper requires 0.1–600s PCM16 mono 16kHz')
        n=0
        while b:=w.readframes(8192):n+=len(b)
        if n!=frames*2:raise ValueError('Truncated WAV')
    prefix=job/'whisper-result';result=prefix.with_suffix('.json')
    if result.exists():raise ValueError('Stale Whisper output')
    if stop.is_set():raise RuntimeError('Whisper cancelled')
    with (job/'whisper.log').open('wb') as log:
        proc=subprocess.Popen([str(exe),'-m',str(model),'-f',str(wav),'-l',language,'-t',str(max(1,min(4,os.cpu_count() or 1))),'-bs','5','-bo','5','-tp','0.0','-tpi','0.2','-ng','-nfa','-oj','-of',str(prefix)],cwd=exe.parent,stdin=subprocess.DEVNULL,stdout=log,stderr=subprocess.STDOUT,**({'creationflags':subprocess.CREATE_NEW_PROCESS_GROUP} if os.name=='nt' else {'start_new_session':True}))
        try:
            deadline=time.monotonic()+1800
            while proc.poll() is None:
                if stop.wait(.1):raise RuntimeError('Whisper cancelled')
                if time.monotonic()>deadline:raise TimeoutError('Whisper timeout')
            if stop.is_set() or proc.returncode:raise RuntimeError('Whisper CLI failed: '+str(proc.returncode))
        finally:A['kill_owned'](proc)
    if result.is_symlink() or not result.is_file() or result.stat().st_size>8*1024**2:raise ValueError('Whisper JSON output missing or too large')
    raw=result.read_text(encoding='utf8')
    if language!='auto' and json.loads(raw).get('result',{}).get('language')!=language:
        raise ValueError('Whisper model did not honor the selected language; use a multilingual model')
    return parse_result(raw,frames)

def local_model(name):
    if not name.startswith('local:'):return None
    data=json.loads(name[6:]);p=pathlib.Path(data['path'])
    if not p.is_absolute() or p.is_symlink() or not p.is_file() or type(data['size']) is not int or data['size']<=0 or p.stat().st_size!=data['size'] or not re.fullmatch('[0-9a-f]{64}',data['sha256']) or M['digest'](p)!=data['sha256']:raise ValueError('Local Whisper model changed or unavailable')
    return p

def run(root,rid,models,name,job,mode,stop,backend='cpu',device_index=-1,language='auto'):
    if language not in ('auto','ja','en','zh','ko','fr','es','de') or (mode=='setup' and language!='auto'):raise ValueError('Invalid Whisper language')
    device_index,cuda_uuid,metal_identity,vulkan_identity=M['gpu_selection553'](backend,device_index,setup=mode=='setup')
    if vulkan_identity is not None:raise ValueError('This fixed Whisper build has no Vulkan physical identity API')
    if backend=='cpu' and device_index!=-1:raise ValueError('CPU Whisper cannot select a GPU')
    physical={'cuda_uuid':cuda_uuid} if cuda_uuid is not None else {'metal_identity':metal_identity} if metal_identity is not None else {}
    if backend=='cpu':
        exe=runtime(root,rid)
        def infer(exe,model,wav,job,stop):return transcribe(exe,model,wav,job,stop,language)
    else:
        gpu=runpy.run_path(str(HERE/'whisper_desktop531.py'))
        exe=gpu['prepare'](root,rid,backend,stop) if mode=='setup' else gpu['verify'](root,rid,backend,language=language)
        def infer(exe,model,wav,job,stop):
            return gpu['infer'](exe,model,wav,job,stop,device_index=device_index,language=language,**({'retain_metal_receipt':mode=='setup'} if metal_identity is not None else {}),**physical)
    def selected(fetch=False):
        p=local_model(name)
        return p if p is not None else fetch_model(models,name,stop) if fetch else check_model(models,name)
    def verify_again():
        selected()
        if backend=='cpu':runtime(root,rid)
        else:gpu['verify'](root,rid,backend,language=language)
    if mode=='setup':
        model=selected(True);wav=job/'probe.wav'
        with wave.open(str(wav),'wb') as w:w.setparams((1,2,16000,0,'NONE','not compressed'));w.writeframes(bytes(32000))
        infer(exe,model,wav,job,stop)
        verify_again()
        if stop.is_set():raise RuntimeError('Whisper cancelled')
        if cuda_uuid is not None:
            M['require_cuda_uuid552'](cuda_uuid)
            with (job/'gpu-identity552.txt').open('x',encoding='ascii') as f:f.write(cuda_uuid)
        print('Whisper model load and silent PCM inference probe succeeded',flush=True)
    elif mode=='transcribe':
        model=selected();answer=infer(exe,model,job/'audio.wav',job,stop)
        verify_again()
        if stop.is_set():raise RuntimeError('Whisper cancelled')
        (job/'transcript.json').write_text(json.dumps(answer,ensure_ascii=False),encoding='utf8')
    else:raise ValueError('Unknown operation')

if __name__=='__main__':
    stop=threading.Event()
    def watch():
        try:sys.stdin.buffer.raw.read(1)
        finally:stop.set()
    threading.Thread(target=watch,daemon=True).start()
    root,rid,models,name,job,mode,*extra=sys.argv[1:]
    if len(extra)>3:raise ValueError("Unexpected argument")
    backend=extra[0] if extra else "cpu"
    index=M['gpu_cli_selector552'](extra[1]) if len(extra)>=2 else -1
    run(pathlib.Path(root).resolve(),rid,pathlib.Path(models).resolve(),name,pathlib.Path(job).resolve(),mode,stop,backend,index,extra[2] if len(extra)==3 else 'auto')
