"""Owned AivisSpeech worker, adapted from StudioSpeechProvidersR141ifix14a. One verified engine per speech job; no external URL.
stdin closure cancels pending work and kills the owned engine process tree.
"""
from collections import OrderedDict
from concurrent.futures import ThreadPoolExecutor
import io, wave, os, subprocess, shutil
import contextlib, json, pathlib, queue, runpy, sys, threading, urllib.parse, urllib.error, math, re, uuid, stat, hashlib
A=runpy.run_path(str(pathlib.Path(__file__).with_name('aivis_install.py')))
MAX_REQUEST=65536

class ScoreSources:
    """Bounded raw acoustic PCM cache, only inside one owned engine session.
    A fresh lyric/style still runs the real acoustic engine. No disk cache.
    """
    def __init__(self,limit=4*1024**2):
        self.limit=limit;self.bytes=0;self.rows=OrderedDict()
    def clear(self):self.rows.clear();self.bytes=0
    def get(self,key):
        if key not in self.rows:return None
        self.rows.move_to_end(key);return self.rows[key]
    def put(self,key,data):
        if not isinstance(data,bytes) or not 0<len(data)<=self.limit:return
        old=self.rows.pop(key,None)
        if old is not None:self.bytes-=len(old)
        while self.rows and (self.bytes+len(data)>self.limit or len(self.rows)>=128):
            _,old=self.rows.popitem(last=False);self.bytes-=len(old)
        self.rows[key]=data;self.bytes+=len(data)


def request(raw):
    if len(raw)>MAX_REQUEST:raise ValueError('Speech request limit')
    obj=json.loads(raw)
    if not isinstance(obj,dict):raise ValueError('Speech request object required')
    if obj=={'mode':'voices'}:return obj
    if obj.get('mode')=='local_install823':
        if set(obj)!={'mode','sha256'} or not isinstance(obj['sha256'],str) or not re.fullmatch(r'[0-9a-f]{64}',obj['sha256']):raise ValueError('Invalid local AIVMX receipt')
        return obj
    if obj.get('mode')=='hub_install':
        if set(obj)!={'mode','uuid'} or not isinstance(obj['uuid'],str) or not re.fullmatch(r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}',obj['uuid']) or obj['uuid']=='00000000-0000-0000-0000-000000000000':raise ValueError('Invalid Hub UUID')
        return obj
    if obj.get('mode')=='score_batch604':
        if set(obj)!={'mode','style','notes','ticks'} or type(obj['ticks']) is not int or not 39<=obj['ticks']<=28800 or not isinstance(obj['notes'],list) or not 1<=len(obj['notes'])<=128:raise ValueError('Invalid score batch')
        end=0
        for n in obj['notes']:
            if not isinstance(n,dict) or set(n)!={'start','length','midi','intensity','text'} or type(n['start']) is not int or type(n['length']) is not int or n['start']<end or not 39<=n['length']<=9600 or n['start']+n['length']>obj['ticks'] or not isinstance(n['text'],str) or not 1<=len(n['text'])<=32:raise ValueError('Invalid score batch note')
            request(json.dumps(dict(mode='score_note',style=obj['style'],text=n['text'],speed=1,volume=1,midi=n['midi'],intensity=n['intensity'],frames=n['length']*25)))
            end=n['start']+n['length']
        return obj
    base={'mode','style','text','speed','volume'}
    if obj.get('mode')=='score_note':
        if set(obj)!=base|{'midi','intensity','frames'} or any(type(obj[k]) is not int or not lo<=obj[k]<=hi for k,lo,hi in [('midi',24,96),('intensity',1,100),('frames',975,240000)]) or obj['speed']!=1 or obj['volume']!=1:raise ValueError('Invalid score note')
    elif set(obj)!=base or obj.get('mode')!='synthesize':raise ValueError('Unknown speech operation')
    if type(obj['style']) is not int or not 0<=obj['style']<=0xffffffff:raise ValueError('Invalid style')
    if not isinstance(obj['text'],str) or not obj['text'].strip() or len(obj['text'])>12000:raise ValueError('Invalid text')
    for key,lo,hi in [('speed',.5,2),('volume',0,2)]:
        v=obj[key]
        if type(v) not in (int,float) or not math.isfinite(v) or not lo<=v<=hi:raise ValueError('Invalid '+key)
    return obj

def score_source604(call,sid,text):
    q=json.loads(call('/audio_query?'+urllib.parse.urlencode({'speaker':sid,'text':text}),post=True))
    if not isinstance(q,dict):raise ValueError('Invalid audio query')
    q.update(speedScale=1,volumeScale=1,outputSamplingRate=24000,outputStereo=False)
    source=call('/synthesis?'+urllib.parse.urlencode({'speaker':sid}),json.dumps(q).encode(),4*1024**2,180,True)
    A['validate_wav'](source);return source

def score_batch604(req,call,sources,dsp,check,publish):
    """Overlap the next uncached acoustic request with current pitch/WSOLA DSP.
    A single worker owns HTTP synthesis; no simultaneous model instances."""
    sid=req['style'];notes=req['notes'];pcm=bytearray(req['ticks']*50);pieces={}
    def key(n):return (n['text'],n['length'],n['midi'],n['intensity'])
    def raw(n):
        k=(sid,n['text']);source=sources.get(k)
        if source is None:source=score_source604(call,sid,n['text']);sources.put(k,source)
        return source
    with ThreadPoolExecutor(max_workers=1) as executor:
        pending=executor.submit(raw,notes[0])
        for i,n in enumerate(notes):
            check();k=key(n);source=pending.result() if pending is not None else None;check()
            # Only the executor accesses the raw-source LRU during the batch.
            if i+1<len(notes) and key(notes[i+1]) not in pieces and key(notes[i+1])!=k:pending=executor.submit(raw,notes[i+1])
            else:pending=None
            piece=pieces.get(k)
            if piece is None:
                if source is None:raise RuntimeError('Missing score source')
                data,_=dsp['note_wave'](source,n['midi'],n['intensity'],n['length']*25,check);A['validate_wav'](data)
                with wave.open(io.BytesIO(data),'rb') as f:piece=f.readframes(f.getnframes())
                if len(piece)!=n['length']*50 or not any(piece):raise ValueError('Invalid score note PCM')
                pieces[k]=piece
            check();a=n['start']*50;pcm[a:a+len(piece)]=piece;publish(i,piece)
    check();b=io.BytesIO()
    with wave.open(b,'wb') as f:f.setparams((1,2,24000,0,'NONE',''));f.writeframes(pcm)
    return b.getvalue()

def gpu_candidate604(rid):
    # DirectML on Windows accepts supported AMD/Intel as well as NVIDIA.
    if rid=='win-x64':return A['M']['voice_gpu_candidate605'](rid)
    if rid!='linux-x64':return False
    path=shutil.which('nvidia-smi')
    if not path:return False
    try:return subprocess.run([path,'-L'],capture_output=True,timeout=5,check=True).stdout.startswith(b'GPU ')
    except (OSError,subprocess.SubprocessError):return False

@contextlib.contextmanager
def score_session604(exe,home,cancel,rid,req,sources):
    # GPU is admitted only after real first-lyric synthesis. A failed probe
    # closes the owned GPU process before starting the CPU fallback.
    if req['mode']=='score_batch604' and gpu_candidate604(rid):
        stack=contextlib.ExitStack()
        try:
            voices,call=stack.enter_context(A['managed_session'](exe,home,cancel,use_gpu=True,startup_timeout=90))
            first=req['notes'][0]['text'];source=score_source604(call,req['style'],first)
            sources.put((req['style'],first),source)
        except Exception as e:
            stack.close()
            if cancel.is_set():raise
            print('Aivis GPU probe failed; CPU fallback: '+str(e)[:300],file=sys.stderr,flush=True)
        else:
            with stack:
                print('Aivis score backend: GPU mode, first PCM verified',file=sys.stderr,flush=True)
                yield voices,call
            return
    with A['managed_session'](exe,home,cancel) as session:yield session

def local_identity823(model,expected):
    q=model.lstat()
    if not stat.S_ISREG(q.st_mode) or q.st_size<32:raise ValueError('Invalid staged AIVMX')
    fields=runpy.run_path(str(pathlib.Path(__file__).with_name('aivmx_metadata278.py')))['_fields']
    result=None;seen=set()
    with model.open('rb') as f:
        for key,wire,start,stop in fields(f,q.st_size):
            if key!=14 or wire!=2:continue
            if len(seen)>=128 or stop-start>8*1024**2:raise ValueError('AIVMX metadata limits')
            pair={}
            f.seek(start)
            for k,w,x,y in fields(f,stop):
                if k not in (1,2) or w!=2 or k in pair:raise ValueError('Invalid AIVMX metadata entry')
                pair[k]=(x,y)
            if set(pair)!={1,2} or not 0<pair[1][1]-pair[1][0]<=1024:raise ValueError('Invalid AIVMX metadata name')
            x,y=pair[1];f.seek(x);key=f.read(y-x)
            if key in seen:raise ValueError('Duplicate AIVMX metadata')
            seen.add(key)
            if key==b'aivm_manifest':
                x,y=pair[2];f.seek(x);manifest=json.loads(f.read(y-x))
                if manifest.get('model_format')!='ONNX':raise ValueError('AIVMX ONNX manifest required')
                result=str(uuid.UUID(manifest['uuid']))
        f.seek(0)
        if hashlib.file_digest(f,'sha256').hexdigest()!=expected:raise ValueError('Staged AIVMX SHA-256 mismatch')
    if not result or result==str(uuid.UUID(int=0)):raise ValueError('AIVMX model UUID missing')
    return result,q.st_size

def local_install823(call,job,req,cancel):
    model=job/'import823.aivmx'
    identity,size=local_identity823(model,req['sha256'])
    path='/aivm_models/'+identity
    def find_model():
        try:return json.loads(call(path,limit=16*1024**2,timeout=60))
        except urllib.error.HTTPError as e:
            if e.code!=404:raise
            e.close()
            return None
    if find_model() is not None:raise ValueError('This AIVMX UUID is already installed; the existing model was not overwritten')
    boundary='avs823'+uuid.uuid4().hex
    header=(f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="model.aivmx"\r\nContent-Type: application/octet-stream\r\n\r\n').encode('ascii')
    trailer=f'\r\n--{boundary}--\r\n'.encode('ascii')
    def payload():
        count=0
        yield header
        with model.open('rb') as f:
            while data:=f.read(1024*1024):
                if cancel.is_set():raise InterruptedError('AIVMX install cancelled')
                count+=len(data)
                if count>size:raise ValueError('Staged AIVMX grew')
                yield data
        if count!=size:raise ValueError('Staged AIVMX length mismatch')
        yield trailer
    if cancel.is_set():raise InterruptedError('AIVMX install cancelled')
    try:
        call('/aivm_models/install',payload(),timeout=1800,post=True,content_type='multipart/form-data; boundary='+boundary,content_length=len(header)+size+len(trailer))
        info=find_model() or {}
        if info.get('manifest',{}).get('uuid')!=identity:raise ValueError('AIVMX registry UUID mismatch')
        voices=json.loads(call('/speakers',timeout=60))
        def styles(rows):
            for row in rows:
                speaker=row.get('speaker',row)
                for style in speaker.get('styles',[]):
                    if type(style.get('id')) is int and style.get('type','talk')=='talk':yield style['id']
        ids=set(styles(info.get('speakers',[]))) & set(styles(voices))
        if not ids:raise ValueError('Installed AIVMX has no talk style')
        sid=min(ids)
        wav=score_source604(call,sid,'こんにちは。')
        A['validate_wav'](wav)
        data=json.dumps(voices,ensure_ascii=False).encode('utf8')
        if len(data)>4*1024**2:raise ValueError('Voice list limit')
        return data
    except Exception:
        if not cancel.is_set():
            if find_model() is not None:call(path+'/uninstall',timeout=120,delete=True)
        raise

def run(root,rid,job,stdin=None,stdout=None):
    stdin=sys.stdin.buffer.raw if stdin is None else stdin
    stdout=sys.stdout if stdout is None else stdout
    cancel=threading.Event();requests=queue.Queue(maxsize=1)
    def receive():
        try:
            while True:
                line=stdin.readline(MAX_REQUEST+1)
                if not line or len(line)>MAX_REQUEST:break
                try:requests.put_nowait(request(line))
                except (ValueError,queue.Full):break
        finally:cancel.set()
    threading.Thread(target=receive,daemon=True).start()
    def next_request():
        while not cancel.is_set():
            try:return requests.get(timeout=.1)
            except queue.Empty:pass
        return None
    req=next_request()
    if req is None:return
    # Installer and normal production use exactly the same receipt verifier.
    exe=A['verified'](root/A['TAG'],rid)
    with contextlib.redirect_stdout(sys.stderr):
        sources=ScoreSources();dsp=None
        with score_session604(exe,root/'userdata',cancel,rid,req,sources) as (voices,call):
            while req is not None and not cancel.is_set():
                if req['mode'] not in ('score_note','score_batch604'):sources.clear()
                if req['mode']=='voices':
                    data=json.dumps(voices,ensure_ascii=False).encode('utf8');name='voices.json'
                    if len(data)>4*1024**2:raise ValueError('Voice list limit')
                elif req['mode']=='local_install823':
                    data=local_install823(call,job,req,cancel);name='voices.json';voices=json.loads(data)
                elif req['mode']=='hub_install':
                    uid=req['uuid'];installed=json.loads(call('/aivm_models',limit=16*1024**2,timeout=60))
                    if not isinstance(installed,dict):raise ValueError('AIVMX registry format')
                    if uid not in installed:
                        # Only the fixed official Hub endpoint. No caller-controlled URL.
                        url=f'https://api.aivis-project.com/v1/aivm-models/{uid}/download?model_type=AIVMX'
                        call('/aivm_models/install',urllib.parse.urlencode({'url':url}).encode(),timeout=1800,post=True,content_type='application/x-www-form-urlencoded')
                    info=json.loads(call('/aivm_models/'+uid,limit=16*1024**2,timeout=60))
                    voices=json.loads(call('/speakers',timeout=60))
                    # LibrarySpeaker contains the VOICEVOX-compatible styles; use a
                    # style belonging to this model, not an unrelated default voice.
                    def styles(rows):
                        for row in rows:
                            if not isinstance(row,dict):continue
                            speaker=row.get('speaker',row)
                            if isinstance(speaker,dict):
                                for style in speaker.get('styles',[]):
                                    if type(style.get('id')) is int and style.get('type','talk')=='talk':yield style['id']
                    ids=set(styles(info.get('speakers',[]))) & set(styles(voices))
                    if not ids:raise ValueError('Installed model has no available talk style')
                    sid=min(ids);q=json.loads(call('/audio_query?'+urllib.parse.urlencode({'speaker':sid,'text':'こんにちは。'}),post=True))
                    q.update(outputSamplingRate=24000,outputStereo=False)
                    wav=call('/synthesis?'+urllib.parse.urlencode({'speaker':sid}),json.dumps(q).encode(),4*1024**2,180,True)
                    A['validate_wav'](wav)
                    data=json.dumps(voices,ensure_ascii=False).encode('utf8');name='voices.json'
                    if len(data)>4*1024**2:raise ValueError('Voice list limit')
                elif req['mode']=='score_batch604':
                    ids={s['id'] for v in voices for s in v.get('styles',[]) if type(s.get('id')) is int and s.get('type','talk')=='talk'}
                    if req['style'] not in ids:raise ValueError('Uninstalled talk style')
                    if dsp is None:dsp=runpy.run_path(str(pathlib.Path(__file__).with_name('aivis_score296.py')))
                    def check():
                        if cancel.is_set():raise InterruptedError('score cancelled')
                    def publish(i,piece):
                        check();temp=job/'note604.tmp';temp.write_bytes(piece);temp.replace(job/f'note604-{i}.pcm')
                        stdout.write(f'NOTE604 {i}\n');stdout.flush()
                    data=score_batch604(req,call,sources,dsp,check,publish);name='dialogue.wav'
                else:
                    sid=req['style'];ids={s['id'] for v in voices for s in v.get('styles',[]) if type(s.get('id')) is int and s.get('type','talk')=='talk'}
                    if sid not in ids:raise ValueError('Uninstalled talk style')
                    scored=req['mode']=='score_note';key=(sid,req['text'])
                    source=sources.get(key) if scored else None
                    if source is None:
                        q=json.loads(call('/audio_query?'+urllib.parse.urlencode({'speaker':sid,'text':req['text']}),post=True))
                        if not isinstance(q,dict):raise ValueError('Invalid audio query')
                        q.update(speedScale=req['speed'],volumeScale=req['volume'],outputSamplingRate=24000,outputStereo=False)
                        source=call('/synthesis?'+urllib.parse.urlencode({'speaker':sid}),json.dumps(q).encode(),(4 if scored else 64)*1024**2,180,True)
                        A['validate_wav'](source,allow_silence=not scored and req['volume']==0)
                    data=source;name='dialogue.wav'
                    if scored:
                        def check():
                            if cancel.is_set():raise InterruptedError('score cancelled')
                        check()
                        if dsp is None:dsp=runpy.run_path(str(pathlib.Path(__file__).with_name('aivis_score296.py')))
                        data,_=dsp['note_wave'](source,req['midi'],req['intensity'],req['frames'],check)
                        A['validate_wav'](data);check();sources.put(key,source)
                if cancel.is_set():break
                temp=job/(name+'.tmp');temp.write_bytes(data);temp.replace(job/name)
                stdout.write('OK '+name+'\n');stdout.flush()
                req=next_request()
if __name__=='__main__':run(pathlib.Path(sys.argv[1]).resolve(),sys.argv[2],pathlib.Path(sys.argv[3]).resolve())
