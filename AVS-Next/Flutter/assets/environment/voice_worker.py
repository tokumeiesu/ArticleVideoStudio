"""App-managed VOICEVOX CORE worker; no HTTP server. Trusted runtime only."""
import argparse, hashlib, io, json, math, os, re, wave
from pathlib import Path

def cpu_threads():
    # App supplies the effective session policy after job admission. Legacy standalone default stays 4.
    raw=os.environ.get('AVS_GENERATION_CPU_THREADS',str(max(1,min(8,(os.cpu_count() or 2)-2))))
    if raw not in tuple(str(n) for n in range(1,9)):
        raise ValueError('invalid generation CPU thread policy')
    return int(raw)

RATE=24000
MAX_FRAMES=RATE*300

def unique(pairs):
    d={}
    for k,v in pairs:
        if k in d: raise ValueError('duplicate JSON key')
        d[k]=v
    return d

def read_json(path,limit=262144):
    with path.open('rb') as f: b=f.read(limit+1)
    if len(b)>limit: raise ValueError('JSON limit')
    return json.loads(b,object_pairs_hook=unique,parse_constant=lambda _: (_ for _ in ()).throw(ValueError('nonfinite')))

def exact(x,keys):
    if not isinstance(x,dict) or set(x)!=set(keys.split()): raise ValueError('unexpected fields')

def number(x,lo,hi):
    if type(x) not in (int,float) or not math.isfinite(x) or not lo<=x<=hi: raise ValueError('number range')
    return x

def text(x,maxlen):
    if not isinstance(x,str) or not x.strip() or len(x.encode('utf-8'))>maxlen or any(ord(c)<32 for c in x): raise ValueError('text limit')
    return x

def path_under(root,name):
    if not isinstance(name,str) or not re.fullmatch(r'[A-Za-z0-9_.-]+(?:/[A-Za-z0-9_.-]+)*',name) or any(p in ('.','..') for p in name.split('/')): raise ValueError('asset path')
    p=root
    for seg in name.split('/'):
        p=p/seg
        if p.is_symlink(): raise ValueError('asset link')
    if not p.resolve().is_relative_to(root.resolve()): raise ValueError('asset escape')
    return p

def model_hash(p):
    if not p.is_file() or not 0<p.stat().st_size<=2*1024**3: raise ValueError('VVM size')
    with p.open('rb') as f:
        h=hashlib.sha256()
        for block in iter(lambda:f.read(1024**2),b''): h.update(block)
        return h.hexdigest()

def request(d):
    if not isinstance(d,dict) or type(d.get('schema')) is not int or d['schema'] not in (1,2): raise ValueError('request schema')
    score=d['schema']==2
    exact(d,'schema lines speed pitch intonation volume gapMs'+(' notes scoreTicks' if score else ''))
    if not isinstance(d['lines'],list) or not 1<=len(d['lines'])<=(2048 if score else 32): raise ValueError('request lines')
    if score:
        if type(d['scoreTicks']) is not int or not 1<=d['scoreTicks']<=288000 or not isinstance(d['notes'],list) or len(d['notes'])!=len(d['lines']): raise ValueError('score bounds')
        last=0
        for note in d['notes']:
            exact(note,'start length midi intensity')
            if any(type(v) is not int for v in note.values()) or not 39<=note['length']<=9600 or not 24<=note['midi']<=96 or not 1<=note['intensity']<=100 or note['start']<last or note['start']+note['length']>d['scoreTicks']: raise ValueError('note bounds')
            last=note['start']+note['length']
    for k,lo,hi in [('speed',.5,2),('pitch',-.15,.15),('intonation',0,2),('volume',0,2),('gapMs',0,2000)]: number(d[k],lo,hi)
    if type(d['gapMs']) is not int: raise ValueError('gap')
    for line in d['lines']:
        exact(line,'styleId text'); s=line['styleId']
        if type(s) is not int or not 0<=s<=2147483647: raise ValueError('style')
        text(line['text'],1024)
    return d

def manifest(root,requested):
    m=read_json(root/'manifest.json');exact(m,'schema onnxruntime dictionary models')
    if m['schema']!=1 or not isinstance(m['models'],list) or not 1<=len(m['models'])<=64: raise ValueError('manifest schema')
    onnx=path_under(root,m['onnxruntime']);dictionary=path_under(root,m['dictionary'])
    if not onnx.is_file() or not dictionary.is_dir(): raise ValueError('runtime assets missing')
    styles={}; needed=[]
    for row in m['models']:
        exact(row,'file sha256 styles credit license')
        p=path_under(root,row['file']); credit=text(row['credit'],512); license=text(row['license'],2048)
        if p.suffix!='.vvm' or not isinstance(row['sha256'],str) or not re.fullmatch('[0-9a-f]{64}',row['sha256']): raise ValueError('VVM identity')
        if not isinstance(row['styles'],list) or not 1<=len(row['styles'])<=128: raise ValueError('styles')
        ids=set()
        for sid in row['styles']:
            if type(sid) is not int or not 0<=sid<=2147483647 or sid in styles: raise ValueError('style conflict')
            styles[sid]=(credit,license);ids.add(sid)
        if ids & requested:
            if model_hash(p)!=row['sha256']: raise ValueError('VVM hash mismatch')
            needed.append((p,ids))
    if not requested<=styles.keys(): raise ValueError('style unavailable')
    return onnx,dictionary,needed,styles

def pcm(wav):
    if not isinstance(wav,bytes) or len(wav)>MAX_FRAMES*2+65536: raise ValueError('WAV limit')
    with wave.open(io.BytesIO(wav),'rb') as w:
        if (w.getnchannels(),w.getsampwidth(),w.getframerate(),w.getcomptype())!=(1,2,RATE,'NONE') or not 0<w.getnframes()<=MAX_FRAMES: raise ValueError('PCM format')
        n=w.getnframes();data=w.readframes(n)
        if len(data)!=n*2: raise ValueError('truncated WAV')
        return data,n

def note_query(q,note):
    # VOICEVOX AudioQuery uses log Hz, consonant/vowel seconds, and zero for unvoiced moras.
    from math import log
    moras=[]
    for phrase in q.accent_phrases:
        moras.extend(phrase.moras)
        if phrase.pause_mora is not None: moras.append(phrase.pause_mora)
    total=sum((m.consonant_length or 0)+m.vowel_length for m in moras)
    if not math.isfinite(total) or total<=0 or not any(m.pitch>0 for m in moras): raise ValueError('unvoiced score note')
    scale=note['length']/960/total
    for m in moras:
        if m.consonant_length is not None: m.consonant_length*=scale
        m.vowel_length*=scale
        if m.pitch>0: m.pitch=log(440*2**((note['midi']-69)/12))
    q.speed_scale=1;q.pitch_scale=0;q.intonation_scale=1;q.volume_scale=note['intensity']/100
    q.pre_phoneme_length=0;q.post_phoneme_length=0

def score_piece(data,n,frames):
    import array,sys
    if sys.byteorder!='little': raise ValueError('PCM endianness')
    if abs(n-frames)>max(2400,frames//8): raise ValueError('note duration out of tolerance')
    a=array.array('h');a.frombytes(data[:min(n,frames)*2]);ramp=min(120,len(a)//2)
    if ramp:
        for i in range(ramp):
            gain=(i+1)/ramp;a[i]=round(a[i]*gain);a[-i-1]=round(a[-i-1]*gain)
    return a.tobytes()+b'\0'*(2*(frames-len(a)))

def synth605(onnx,dictionary,mode,override=None):
    import os
    # Retain the DLL search handle through inference. The path was admitted by
    # the owner before this worker starts (or from a verified installation).
    handle=os.add_dll_directory(str(override.parent)) if override is not None and os.name=='nt' else None
    try:
        from voicevox_core.blocking import Onnxruntime,OpenJtalk,Synthesizer
        synth=Synthesizer(Onnxruntime.load_once(filename=str(override or onnx)),OpenJtalk(str(dictionary)),acceleration_mode=mode,cpu_num_threads=cpu_threads())
        if mode=='GPU' and not getattr(synth,'is_gpu_mode',False):raise RuntimeError('VOICEVOX forced GPU mode not active')
        return synth,handle
    except BaseException:
        if handle is not None:handle.close()
        raise

def run(runtime,job,approved,stream_notes=False,pack_entries=None,onnx605=None,force_gpu605=False):
    d=request(read_json(job/'request.json',4*1024*1024)); root=runtime/'voicevox'
    if hashlib.sha256((root/'manifest.json').read_bytes()).hexdigest()!=approved: raise ValueError('manifest approval mismatch')
    if stream_notes and d['schema']!=2: raise ValueError('streaming requires score schema')
    requested={x['styleId'] for x in d['lines']}
    if pack_entries is None:onnx,dictionary,models,styles=manifest(root,requested)
    else:
        onnx,dictionary,_,_=manifest(root,set());models=[];styles={}
        for path,sha,rows,ids,name in pack_entries:
            if not requested&ids:continue
            if model_hash(path)!=sha:raise ValueError('VVM pack hash mismatch')
            models.append((path,ids))
            for sid in ids:styles[sid]=('VOICEVOX: '+name,'https://voicevox.hiroshiba.jp/term/')
        if not requested<=styles.keys():raise ValueError('style unavailable')
    from voicevox_core.blocking import Onnxruntime,OpenJtalk,Synthesizer,VoiceModelFile
    synth,dll605=synth605(onnx,dictionary,'GPU' if force_gpu605 else ('AUTO' if d['schema']==2 else 'CPU'),onnx605)
    if d['schema']==2:print('VOICEVOX score backend: '+('GPU' if getattr(synth,'is_gpu_mode',False) else 'CPU'),file=__import__('sys').stderr,flush=True)
    for p,ids in models:
        with VoiceModelFile.open(str(p)) as model:
            actual={s.id for speaker in model.metas for s in speaker.styles}
            if not ids<=actual: raise ValueError('VVM style mismatch')
            synth.load_voice_model(model)
    pieces=[]; cues=[];pos=0; gap=RATE*d['gapMs']//1000;cache={}
    for i,line in enumerate(d['lines']):
        sid=line['styleId'];note=d['notes'][i] if d['schema']==2 else None
        key=(sid,line['text'],note['length'],note['midi'],note['intensity']) if note else None
        if key is not None and key in cache:data,n=cache[key],note['length']*25
        else:
            q=synth.create_audio_query(line['text'],sid)
            q.speed_scale=d['speed'];q.pitch_scale=d['pitch'];q.intonation_scale=d['intonation'];q.volume_scale=d['volume'];q.output_sampling_rate=RATE;q.output_stereo=False
            if note:note_query(q,note)
            data,n=pcm(synth.synthesis(q,sid))
            if note:
                n_target=note['length']*25;data=score_piece(data,n,n_target);n=n_target
                if not any(data):raise ValueError('silent voice score note')
                cache[key]=data
        if note:
            start=note['start']*25;pieces.append(b'\0'*((start-pos)*2));pos=start
        elif i: pieces.append(b'\0'*(gap*2));pos+=gap
        if pos+n>MAX_FRAMES: raise ValueError('total audio limit')
        credit,license=styles[sid];cues.append({'styleId':sid,'text':line['text'],'startSample':pos,'endSample':pos+n,'credit':credit,'license':license});pieces.append(data);pos+=n
        if stream_notes:
            # Publish only completed, exact-duration little-endian PCM; the reader
            # can consume this note while the same synthesizer renders the next.
            part=job/f'note-{i:04d}.pcm.tmp'; target=job/f'note-{i:04d}.pcm'
            with part.open('xb') as f: f.write(data)
            part.replace(target)
        print(f'{i+1}/{len(d["lines"])}',flush=True)
    if d['schema']==2:
        total=d['scoreTicks']*25;pieces.append(b'\0'*((total-pos)*2));pos=total
    # Only commit a completion record after the full WAV is closed.
    out=job/'dialogue.wav'
    with out.open('xb') as f:
        with wave.open(f,'wb') as w:w.setparams((1,2,RATE,0,'NONE','not compressed'));w.writeframes(b''.join(pieces))
    result={'schema':1,'provider':'VOICEVOX CORE','sampleRate':RATE,'samples':pos,'audio':'dialogue.wav','sha256':model_hash(out),'cues':cues,'backend605':'GPU' if getattr(synth,'is_gpu_mode',False) else 'CPU'}
    with (job/'result.json').open('x',encoding='utf-8') as f:json.dump(result,f,ensure_ascii=False,allow_nan=False)

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--runtime',type=Path,required=True);p.add_argument('--job',type=Path,required=True);p.add_argument('--manifest-sha256',required=True);p.add_argument('--stream-notes',action='store_true');p.add_argument('--onnx605',type=Path);p.add_argument('--force-gpu605',action='store_true');a=p.parse_args();run(a.runtime,a.job,a.manifest_sha256,a.stream_notes,onnx605=a.onnx605,force_gpu605=a.force_gpu605)

# 592: Native song styles are separate from the talk registry. Only already
# admitted, pinned VVMs are candidates; selected files are hashed before load.
def singing_registry592(entries):
    import zipfile
    result={}
    for path,sha,_,_,_ in entries:
        with zipfile.ZipFile(path) as z:
            info=z.getinfo('metas.json')
            if not 0<info.file_size<=1024**2:raise ValueError('VVM metadata limit')
            rows=json.loads(z.read(info))
        for row in rows:
            for style in row['styles']:
                kind=style.get('type','talk')
                if kind not in ('sing','singing_teacher','frame_decode'):continue
                sid=style['id']
                if type(sid)!=int or not 0<=sid<=2147483647 or sid in result:raise ValueError('sing style conflict')
                name=text(row['name'],512)+' / '+text(style['name'],512)
                result[sid]=(kind,name,path,sha)
    return result

def singing_choices592(registry):
    teachers=sorted(k for k,v in registry.items() if v[0] in ('sing','singing_teacher'))
    return [{'id':sid,'name':v[1],'teacher':sid if v[0]=='sing' else next((k for k in teachers if registry[k][2]==v[2]),teachers[0])}
            for sid,v in sorted(registry.items()) if teachers and v[0] in ('sing','frame_decode')]

def native_frames592(d):
    # The CORE frame rate is 93.75 Hz, or 256 samples at 24 kHz.
    # Round absolute boundaries rather than accumulating rounding errors.
    def frame(t):return (t*25+128)//256
    out=[(15,'',None)];end=0
    for note,line in zip(d['notes'],d['lines']):
        a,b=frame(note['start']),frame(note['start']+note['length'])
        if a>end:out.append((a-end,'',None))
        if b<=a:raise ValueError('song note shorter than a frame')
        out.append((b-a,line['text'],note['midi']));end=b
    total=frame(d['scoreTicks'])
    out.append((15+total-end,'',None))
    return out

def native_pcm592(d,wav,frames):
    import array,sys
    if sys.byteorder!='little':raise ValueError('PCM endianness')
    data,n=pcm(wav)
    if n!=frames*256:raise ValueError('native singing sample count mismatch')
    # Remove the required leading rest; use original tick boundaries. Preserve
    # the strict silent-rest contract of the existing AVS segment assembler.
    a=array.array('h');a.frombytes(data[15*512:]);out=array.array('h',[0])*(d['scoreTicks']*25)
    for note in d['notes']:
        start=note['start']*25;length=note['length']*25;ramp=min(120,length//2);signal=False
        for j in range(length):
            x=round(a[start+j]*note['intensity']/100*min(1,(j+1)/max(1,ramp),(length-j)/max(1,ramp)))
            out[start+j]=x;signal|=x!=0
        if not signal:raise ValueError('silent native singing note')
    return out.tobytes()

def native_song592(runtime,job,entries,onnx605=None,force_gpu605=False):
    d=request(read_json(job/'request.json'))
    if d['schema']!=2 or d['scoreTicks']>28800 or len(d['notes'])>128:raise ValueError('native score bounds')
    ids={x['styleId'] for x in d['lines']}
    if len(ids)!=1:raise ValueError('one singer per score')
    sid=next(iter(ids));registry=singing_registry592(entries)
    choice=next((r for r in singing_choices592(registry) if r['id']==sid),None)
    if choice is None:raise ValueError('verified native singing model or teacher missing')
    teacher=choice['teacher'];models={registry[k][2]:registry[k][3] for k in (sid,teacher)}
    for path,sha in models.items():
        if model_hash(path)!=sha:raise ValueError('singing VVM hash mismatch')
    onnx,dictionary,_,_=manifest(runtime/'voicevox',set())
    from voicevox_core import Note,Score
    from voicevox_core.blocking import Onnxruntime,OpenJtalk,Synthesizer,VoiceModelFile
    synth,dll605=synth605(onnx,dictionary,'GPU' if force_gpu605 else 'AUTO',onnx605)
    for path in models:
        with VoiceModelFile.open(str(path)) as model:synth.load_voice_model(model)
    frames=native_frames592(d)
    query=synth.create_sing_frame_audio_query(Score([Note(length,lyric,key=key) for length,lyric,key in frames]),teacher)
    data=native_pcm592(d,synth.frame_synthesis(query,sid),sum(n[0] for n in frames))
    out=job/'dialogue.wav'
    with out.open('xb') as f:
        with wave.open(f,'wb') as w:w.setparams((1,2,RATE,0,'NONE','not compressed'));w.writeframes(data)
    (job/'result.json').write_text(json.dumps({'samples':len(data)//2,'sha256':model_hash(out),'styleId':sid,'teacher':teacher,'backend605':'GPU' if getattr(synth,'is_gpu_mode',False) else 'CPU'}),encoding='utf8')
    print(f'{len(d["notes"])}/{len(d["notes"])}',flush=True)
