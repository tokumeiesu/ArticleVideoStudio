"""Foundation StudioClassicBank342 and StudioMobileTeto342.Score port.
Data admission and score preparation only; no OpenUtau renderer.
"""
import hashlib, json, math, os, pathlib, stat, unicodedata, zipfile
from contextlib import nullcontext
MAX_ARCHIVE=1024**3
MAX_EXPANDED=2*1024**3
MAX_ENTRIES=30000
MAX_FILE=32*1024**2
META={'oto.ini','character.txt','character.yaml','character.yml','prefix.map','readme.txt'}

def inspect_bank(path, destination=None, verify_tree=False):
    p=pathlib.Path(path)
    if p.is_symlink() or not p.is_file() or not 0<p.stat().st_size<=MAX_ARCHIVE:raise ValueError('Voicebank ZIP limit')
    tree=pathlib.Path(destination) if destination is not None else None
    if tree is not None:
        if tree.is_symlink() or not tree.is_dir() or (not verify_tree and any(tree.iterdir())):raise ValueError('Expected private empty extraction directory')
    files={};otos={};total=0;waves=0;characters=0;oto_bytes=0;expected={};directories=set()
    with zipfile.ZipFile(p,metadata_encoding='cp932') as z:
        infos=z.infolist()
        if not 0<len(infos)<=MAX_ENTRIES:raise ValueError('Voicebank file count limit')
        for e in infos:
            name=e.orig_filename.replace('\\','/');parts=name.rstrip('/').split('/')
            if len(name)>1024 or len(parts)>32 or any(len(x.encode('utf-8'))>255 or not x or x in ('.','..') or ':' in x or any(unicodedata.category(c)=='Cc' for c in x) for x in parts) or stat.S_ISLNK(e.external_attr>>16):raise ValueError('Unsafe bank path')
            if e.is_dir():continue
            base=parts[-1].lower();ext=pathlib.PurePosixPath(base).suffix
            if ext not in ('.wav','.frq') and base not in META:continue
            key=unicodedata.normalize('NFC','/'.join(parts)).casefold()
            if key in files or not 0<=e.file_size<=MAX_FILE or total+e.file_size>MAX_EXPANDED:raise ValueError('Voicebank extraction limit/duplicate')
            total+=e.file_size;files[key]=ext
            if base=='oto.ini':
                oto_bytes+=e.file_size
                if e.file_size>2*1024**2 or oto_bytes>32*1024**2:raise ValueError('oto limit')
            # Legacy Extract: stream only admitted assets into an isolated tree.
            target=None;digest=hashlib.sha256()
            if tree is not None:
                target=tree.joinpath(*parts)
                for i in range(1,len(parts)):
                    parent=tree.joinpath(*parts[:i]);directories.add('/'.join(parts[:i]))
                    if parent.is_symlink():raise ValueError('Voicebank directory link')
                    if not verify_tree:parent.mkdir(exist_ok=True)
                    elif not parent.is_dir():raise ValueError('Voicebank directory missing')
                if verify_tree and (target.is_symlink() or not target.is_file()):raise ValueError('Voicebank file missing or linked')
            with z.open(e) as f, (target.open('xb') if target is not None and not verify_tree else nullcontext()) as out:
                head=f.read(min(12,e.file_size));count=len(head);data=bytearray(head) if base=='oto.ini' else None
                digest.update(head)
                if out is not None:out.write(head)
                while b:=f.read(65536):
                    count+=len(b)
                    if count>e.file_size:raise ValueError('Voicebank entry length mismatch')
                    digest.update(b)
                    if out is not None:out.write(b)
                    if data is not None:data.extend(b)
                if count!=e.file_size:raise ValueError('Voicebank entry length mismatch')
            if target is not None:
                expected['/'.join(parts)]=digest.hexdigest()
                if verify_tree:
                    if target.stat().st_size!=e.file_size:raise ValueError('Expanded voicebank size mismatch')
                    with target.open('rb') as f:actual=hashlib.file_digest(f,'sha256').hexdigest()
                    if actual!=digest.hexdigest():raise ValueError('Expanded voicebank hash mismatch')
            if ext=='.wav':
                if len(head)!=12 or head[:4]!=b'RIFF' or head[8:]!=b'WAVE':raise ValueError('Voicebank WAV header')
                waves+=1
            if base=='character.txt':characters+=1
            if data is not None:otos[key]=bytes(data)
        if not characters or not otos or not waves:raise ValueError('Classic character.txt / oto.ini / WAV missing')
        refs=0
        for key,raw in otos.items():
            try:text=raw.decode('utf-8-sig')
            except UnicodeDecodeError:text=raw.decode('cp932')
            parent=key.rpartition('/')[0]
            for line in text.splitlines():
                if not line.strip():continue
                name,sep,_=line.partition('=')
                if not sep or not name or any(x in name for x in '/\\:') or not name.lower().endswith('.wav'):raise ValueError('oto audio reference')
                dest=unicodedata.normalize('NFC',('/'.join((parent,name)) if parent else name)).casefold()
                if files.get(dest)!='.wav':raise ValueError('oto audio reference missing')
                refs+=1
        if not refs:raise ValueError('No oto audio references')
    if tree is not None:
        actual=set();actual_dirs=set()
        for current,dirs,names in os.walk(tree,followlinks=False):
            for name in dirs+names:
                entry=pathlib.Path(current)/name
                if entry.is_symlink():raise ValueError('Expanded voicebank link')
                relative=entry.relative_to(tree).as_posix()
                if entry.is_dir():actual_dirs.add(relative)
                elif entry.is_file():actual.add(relative)
                else:raise ValueError('Expanded voicebank special entry')
                if len(actual)+len(actual_dirs)>MAX_ENTRIES*4:raise ValueError('Expanded voicebank entry limit')
        if actual!=set(expected) or actual_dirs!=directories:raise ValueError('Expanded voicebank unexpected entries')
    return {'files':len(files),'waves':waves,'characters':characters,'oto_files':len(otos),'references':refs,'expanded_bytes':total}

def score(phrases,speed,pitch,intonation,volume):
    for v,lo,hi in ((speed,.5,2),(pitch,-.15,.15),(intonation,0,2),(volume,0,2)):
        if type(v) not in (int,float) or not math.isfinite(v) or not lo<=v<=hi:raise ValueError('Score parameter range')
    if not isinstance(phrases,list) or not 1<=len(phrases)<=64:raise ValueError('Accent phrase count')
    notes=[];total=0
    def add(length,tone,lyric,intensity):
        nonlocal total
        total+=length
        if len(notes)>=128 or total>28800:raise ValueError('Score limit')
        notes.append(dict(length=length,tone=tone,lyric=lyric,intensity=intensity))
    def clamp(v,a,b):return max(a,min(b,v))
    for phrase in phrases:
        accent=phrase['accent'];moras=phrase['moras']
        if type(accent) is not int or not isinstance(moras,list) or not 0<=accent<=len(moras) or len(moras)>128:raise ValueError('Accent phrase format')
        for i,m in enumerate(moras,1):
            t=m['text'];v=m['vowel']
            if not isinstance(t,str) or not isinstance(v,str):raise ValueError('Mora format')
            length=clamp(round((90 if v=='cl' else 125)/speed),35,250)
            if t=='ッ' or v=='cl':add(length,60,'R',0);continue
            if t=='ー' and notes and notes[-1]['lyric']!='R':
                total+=length
                if total>28800:raise ValueError('Score limit')
                notes[-1]['length']+=length;continue
            lyric=''.join(chr(ord(c)-0x60) if 'ァ'<=c<='ヶ' else c for c in t)
            if not 1<=len(lyric)<=32 or any(unicodedata.category(c)=='Cc' for c in lyric):raise ValueError('Mora lyric')
            tone=clamp(round(62+(-2 if accent>0 and i>accent else 1)*intonation+pitch*12/math.log(2)),48,78)
            add(length,tone,lyric,90)
        if isinstance(phrase.get('pause_mora'),dict):add(clamp(round(180/speed),45,360),60,'R',0)
    if not any(n['lyric']!='R' for n in notes):raise ValueError('No voiced notes')
    return {'segments':notes,'length':total,'volume':volume}

# Foundation StudioMobileTeto342.Render: split at 32 UTF-16 units or sentence
# punctuation. Keep the native score's short mora durations, not the MIDI
# draft's quantization. No synthetic waveform or substitute engine.
def speech_chunks(text):
    if not isinstance(text,str):raise ValueError('Speech text type')
    text=text.strip()
    if not text or len(text.encode('utf8'))>1024:raise ValueError('Speech text limit')
    import re
    text=re.sub(r'[\r\n\t]+',' ',text)
    if any(unicodedata.category(c)=='Cc' for c in text):raise ValueError('Speech control character')
    chunks=[];buf='';units=0
    for c in text:
        buf+=c;units+=2 if ord(c)>65535 else 1
        if units>=32 or c in '。！？':
            if buf.strip():chunks.append(buf.strip())
            buf='';units=0
    if buf.strip():chunks.append(buf.strip())
    if not 1<=len(chunks)<=32:raise ValueError('Speech chunk limit')
    return chunks

def speech_plan(plan):
    if not isinstance(plan,dict) or set(plan)!={'segments','length','volume'}:raise ValueError('Speech plan fields')
    rows=plan['segments'];volume=plan['volume']
    if not isinstance(rows,list) or not 1<=len(rows)<=128 or type(volume) not in (int,float) or not math.isfinite(volume) or not 0<=volume<=2:raise ValueError('Speech plan bounds')
    result=[];total=0
    for n in rows:
        if not isinstance(n,dict) or set(n)!={'length','tone','lyric','intensity'}:raise ValueError('Speech segment fields')
        length,pitch,lyric,intensity=(n[k] for k in ('length','tone','lyric','intensity'))
        if any(type(x) is not int for x in (length,pitch,intensity)) or not 1<=length<=7680 or not 24<=pitch<=96 or not isinstance(lyric,str) or not 1<=len(lyric.encode('utf-16-le'))//2<=32 or lyric!=lyric.strip() or any(unicodedata.category(c)=='Cc' for c in lyric):raise ValueError('Speech segment bounds')
        if (lyric=='R' and intensity!=0) or (lyric!='R' and (lyric.upper()=='R' or length<10 or not 1<=intensity<=100)):raise ValueError('Speech intensity/rest')
        total+=length;result.append(dict(Length=length,Pitch=pitch,Lyric=lyric,Intensity=intensity))
    if type(plan['length']) is not int or plan['length']!=total or total>28800 or not any(n['Lyric']!='R' for n in result):raise ValueError('Speech plan duration/voice')
    return result

# Exact legacy score converter (Foundation05.39 teto_score372.py); renderer imports omitted.
def draft_from_plan(plan,extended=False):
    if not isinstance(plan,list) or not 1<=len(plan)<=(2048 if extended else 128):raise ValueError('invalid vocal segment count')
    t=0; notes=[]; lyrics=[]
    for n in plan:
        length=n['Length']; pitch=n['Pitch']; lyric=n['Lyric']; intensity=n['Intensity']
        if any(type(v) is not int for v in (length,pitch,intensity)) or not 1<=length<=7680 or not 24<=pitch<=96:raise ValueError('invalid segment')
        if not isinstance(lyric,str) or not lyric or lyric!=lyric.strip() or any(unicodedata.category(ch) in ('Cc','Cs') for ch in lyric) or len(lyric.encode('utf-16-le'))>64:raise ValueError('invalid lyric')
        if lyric!='R' and (lyric.upper()=='R' or not 1<=intensity<=100 or length<10):raise ValueError('invalid voiced segment')
        if lyric!='R':
            ident=len(notes)+1
            notes.append(dict(id=ident,start=t,duration=length,pitch=pitch,velocity=max(1,min(127,round(intensity*127/100))),channel=0,program=0))
            lyrics.append(dict(noteId=ident,lyric=lyric,alias=''))
        t+=length
    if not notes or t>(288000 if extended else 28800):raise ValueError('invalid vocal score')
    return dict(schema=1,ppq=480,tempos=[dict(tick=0,usPerQuarter=500000)],notes=notes),lyrics


def export_score(plan):
    """Convert the mobile score into legacy renderer inputs and portable UST/SMF.
    No singer registration or audio rendering is performed here.
    """
    import base64,struct
    if not isinstance(plan,dict) or set(plan)!={'segments','length','volume'}:raise ValueError('Invalid mobile score')
    segments=plan['segments'];volume=plan['volume']
    if not isinstance(segments,list) or not 1<=len(segments)<=128 or type(volume) not in (int,float) or not math.isfinite(volume) or not 0<=volume<=2:raise ValueError('Invalid score parameters')
    converted=[]
    for n in segments:
        if not isinstance(n,dict) or set(n)!={'length','tone','lyric','intensity'}:raise ValueError('Invalid mobile segment')
        if n['lyric']=='R' and n['intensity']!=0:raise ValueError('Rest intensity must be zero')
        converted.append(dict(Length=n['length'],Pitch=n['tone'],Lyric=n['lyric'],Intensity=n['intensity']))
    draft,lyrics=draft_from_plan(converted)
    if type(plan['length']) is not int or sum(n['Length'] for n in converted)!=plan['length']:raise ValueError('Score length mismatch')
    ust=['[#VERSION]','UST Version1.2','Charset=UTF-8','[#SETTING]','Tempo=120','Tracks=1','Mode2=True']
    for i,n in enumerate(converted):
        ust.extend([f'[#%04d]'%i,f"Length={n['Length']}",f"Lyric={n['Lyric']}",f"NoteNum={n['Pitch']}",f"Intensity={n['Intensity']}"])
    ust.append('[#TRACKEND]')
    def vlq(v):
        if not 0<=v<=0x0fffffff:raise ValueError('MIDI delta range')
        b=[v&127];v>>=7
        while v:b.append((v&127)|128);v>>=7
        return bytes(reversed(b))
    track=bytearray(b'\x00\xff\x51\x03\x07\xa1\x20');end=0
    for note,lyric in zip(draft['notes'],lyrics):
        text=lyric['lyric'].encode('utf-8')
        track.extend(vlq(note['start']-end)+b'\xff\x05'+vlq(len(text))+text)
        track.extend(bytes((0,0x90,note['pitch'],note['velocity'])))
        track.extend(vlq(note['duration'])+bytes((0x80,note['pitch'],0)))
        end=note['start']+note['duration']
    track.extend(vlq(plan['length']-end)+b'\xff\x2f\x00')
    midi=b'MThd'+struct.pack('>IHHH',6,0,1,480)+b'MTrk'+struct.pack('>I',len(track))+track
    return {'score':draft,'lyrics':lyrics,'legacy_plan':converted,'length':plan['length'],'volume':volume,'ust':'\n'.join(ust)+'\n','midi':base64.b64encode(midi).decode('ascii'),'renderer_verified':False}

def alias_preflight(path,tree,plan):
    # Reuse the exact ZIP/tree admission before reading oto.ini. This is a
    # diagnostic candidate list, not Japanese phonemization or renderer proof.
    inspect_bank(path,tree,True)
    result=export_score(plan);wanted={n['lyric'] for n in result['lyrics']};aliases={k:set() for k in wanted}
    root=pathlib.Path(tree);count=0
    for p in root.rglob('*'):
        if p.name.lower()!='oto.ini' or not p.is_file():continue
        raw=p.read_bytes()
        try:text=raw.decode('utf-8-sig')
        except UnicodeDecodeError:text=raw.decode('cp932')
        for line in text.splitlines():
            if not line.strip():continue
            name,_,spec=line.partition('=');alias,sep,params=spec.partition(',')
            if not sep:continue
            alias=unicodedata.normalize('NFC',alias or pathlib.PurePosixPath(name).stem)
            # A VCV suffix is only a candidate, not a chosen transition.
            lyric=alias.rsplit(' ',1)[-1]
            if lyric in wanted and len(alias.encode('utf-8'))<=100 and not any(unicodedata.category(c) in ('Cc','Cs') for c in alias):
                if len(aliases[lyric])<4:aliases[lyric].add(alias)
                elif alias==lyric and alias not in aliases[lyric]:
                    aliases[lyric].remove(max(aliases[lyric]));aliases[lyric].add(alias)
            count+=1
    result['alias_candidates']=[{'lyric':k,'exact':k in aliases[k],'candidates':sorted(aliases[k])} for k in sorted(wanted)]
    result['oto_rows']=count
    return result

def _recover_host_bank(root,dest,plain):
    # Same rollback-before-commit policy as Next CUDA recovery. The marker
    # lives outside Singers; never scan an uncommitted or partially moved bank.
    import re
    pending=[]
    for candidate in root.glob('avs-bank-recovery-*'):
        if candidate.is_symlink():raise ValueError('Linked host bank recovery')
        if not candidate.is_dir():raise ValueError('Invalid host bank recovery directory')
        marker=candidate/'pending313'
        if marker.exists() or marker.is_symlink():
            plain(marker)
            if not re.fullmatch(r'avs-bank-recovery-[a-z0-9_]+',candidate.name) or not marker.is_file() or marker.stat().st_size!=len(b'AVS-BANK313\n') or marker.read_bytes()!=b'AVS-BANK313\n':raise ValueError('Invalid host bank recovery marker')
            pending.append((candidate,marker))
    if len(pending)>1:raise ValueError('Multiple pending host bank repairs')
    if not pending:return
    recovery,marker=pending[0];old=recovery/'previous';interrupted=recovery/'interrupted'
    for p in (dest,old,interrupted):
        if p.exists() or p.is_symlink():
            plain(p)
            if not p.is_dir():raise ValueError('Invalid host bank recovery tree')
    if old.exists():
        if dest.exists():
            if interrupted.exists():raise ValueError('Host bank recovery collision')
            dest.rename(interrupted)
        old.rename(dest)
    elif not dest.exists():raise ValueError('Host bank recovery missing both trees')
    # Re-entrant after process death during either rename. The old tree is
    # subsequently revalidated against the admitted ZIP; no success on trust.
    marker.unlink()

def stage_host_bank(path,digest,root):
    # Same admitted ZIP/tree contract as Tools/mobile_openutau311.py. Only one
    # official singer tree in this dedicated host. No unverified old bank is scanned.
    import re, tempfile, shutil
    archive=pathlib.Path(path);root=pathlib.Path(root)
    if not isinstance(digest,str) or not re.fullmatch('[0-9a-f]{64}',digest):raise ValueError('Bank digest')
    def plain(p):
        for x in (p,*p.parents):
            if x.is_symlink():raise ValueError('Linked host bank path')
    def check():
        plain(archive)
        if not archive.is_file() or not 0<archive.stat().st_size<=MAX_ARCHIVE:raise ValueError('Bank archive limit')
        with archive.open('rb') as f:
            if hashlib.file_digest(f,'sha256').hexdigest()!=digest:raise ValueError('Bank digest mismatch')
    if not root.is_absolute() or not root.is_dir():raise ValueError('Private host root required')
    plain(root);check();singers=root/'Singers';singers.mkdir(exist_ok=True);plain(singers)
    dest=singers/'official';others=[p for p in singers.iterdir() if p!=dest]
    if others:raise ValueError('Unexpected singer tree; refusing to scan')
    _recover_host_bank(root,dest,plain)
    if dest.exists() or dest.is_symlink():
        plain(dest)
        try:inspect_bank(archive,dest,True);check();return {'sha256':digest,'reused':True}
        except ValueError:pass
    with tempfile.TemporaryDirectory(prefix='avs-ou-bank-',dir=root) as td:
        stage=pathlib.Path(td)/'bank';stage.mkdir();inspect_bank(archive,stage);inspect_bank(archive,stage,True);check()
        marker=None
        if dest.exists():
            import os
            recovery=pathlib.Path(tempfile.mkdtemp(prefix='avs-bank-recovery-',dir=root));old=recovery/'previous';marker=recovery/'pending313'
            # Publish a complete marker before either rename. A crash while
            # writing the temporary marker leaves the original bank untouched.
            temp=recovery/'pending313.tmp'
            with temp.open('xb') as f:f.write(b'AVS-BANK313\n');f.flush();os.fsync(f.fileno())
            temp.rename(marker)
            try:
                dest.rename(old);stage.rename(dest);inspect_bank(archive,dest,True);check();marker.unlink()
            except BaseException:
                _recover_host_bank(root,dest,plain);raise
        else:stage.rename(dest)
    return {'sha256':digest,'reused':False}

def dispatch(raw):
    try:
        r=json.loads(raw)
        if r.get('op')=='bank' and set(r)=={'op','path'}:result=inspect_bank(r['path'])
        elif r.get('op') in ('extract','verify_tree') and set(r)=={'op','path','destination'}:result=inspect_bank(r['path'],r['destination'],r['op']=='verify_tree')
        elif r.get('op')=='stage_host_bank' and set(r)=={'op','path','sha256','destination'}:result=stage_host_bank(r['path'],r['sha256'],r['destination'])
        elif r.get('op')=='score' and set(r)=={'op','phrases','speed','pitch','intonation','volume'}:result=score(r['phrases'],r['speed'],r['pitch'],r['intonation'],r['volume'])
        elif r.get('op')=='speech_chunks' and set(r)=={'op','text'}:result={'chunks':speech_chunks(r['text'])}
        elif r.get('op')=='speech_plan' and set(r)=={'op','plan'}:result={'plan':speech_plan(r['plan'])}
        elif r.get('op')=='export_score' and set(r)=={'op','plan'}:result=export_score(r['plan'])
        elif r.get('op')=='alias_preflight' and set(r)=={'op','path','destination','plan'}:result=alias_preflight(r['path'],r['destination'],r['plan'])
        else:raise ValueError('Unsupported Teto operation')
        return json.dumps({'ok':True,'recipe':result},ensure_ascii=False,allow_nan=False)
    except Exception as e:return json.dumps({'ok':False,'error':str(e)[:1000]},ensure_ascii=False)
