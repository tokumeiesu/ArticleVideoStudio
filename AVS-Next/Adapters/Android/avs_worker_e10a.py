"""AVS embedded worker v1: bounded diagnostics, no external code execution."""
import json
import sys


def run(raw):
    if len(raw.encode('utf-8')) > 1048576:
        raise ValueError('request too large')
    req = json.loads(raw, object_pairs_hook=_unique_pairs)
    if req.get('op') == 'benchmark_e12d':
        if req.get("backend")!="python-cpu":raise ValueError("embedded benchmark supports only standard Python CPU")
        return json.dumps(benchmark_e12d("python-cpu"),ensure_ascii=False)
    if req.get('op') == 'probe':
        import hashlib, ssl, sqlite3, zlib, platform, math, struct
        assert hashlib.sha256(b'abc').hexdigest() == 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
        assert zlib.decompress(zlib.compress(b'AVS')) == b'AVS'
        assert struct.unpack('<I', struct.pack('<I', 42))[0] == 42
        assert math.isqrt(144) == 12
        with sqlite3.connect(':memory:') as db:
            assert db.execute('select 6 * 7').fetchone()[0] == 42
        assert json.loads(json.dumps({'test': '日本語'}, ensure_ascii=False))['test'] == '日本語'
        return json.dumps({'ok': True, 'python': sys.version.split()[0], 'platform': sys.platform,
                           'machine': platform.machine(), 'ssl': ssl.OPENSSL_VERSION,
                           'modules': ['json', 'hashlib', 'ssl', 'sqlite3', 'zlib', 'math', 'struct']}, ensure_ascii=False)
    if req.get('op') == 'inspect':
        graph = req.get('workflow')
        if not isinstance(graph, dict):
            raise ValueError('workflow must be a JSON object')
        if isinstance(graph.get('nodes'), list):
            nodes = graph['nodes']
            if len(nodes)>10000 or any(not isinstance(n,dict) or not isinstance(n.get('type'),str) for n in nodes):
                raise ValueError('invalid UI workflow nodes')
            types = [n['type'] for n in nodes]; kind = 'ui'
        else:
            if len(graph)>10000 or any(not isinstance(n,dict) or not isinstance(n.get('class_type'),str) for n in graph.values()):
                raise ValueError('invalid API workflow nodes')
            types = [n['class_type'] for n in graph.values()]; kind = 'api'
        if not types: raise ValueError('empty workflow')
        unique=sorted(set(types)); return json.dumps({'ok':True,'kind':kind,'nodes':len(types),'distinct':len(unique), 'types':[x[:128] for x in unique[:100]], 'executed':False},ensure_ascii=False)
    if req.get("op")=="jp_normalize": return json.dumps({"ok":True,"text":_jp_normalize(req.get("text"))},ensure_ascii=False)
    if req.get("op")=="jp_plan": return json.dumps(_jp_plan(req.get("text"),req.get("phrases"),req.get("add_blank")),ensure_ascii=False)
    if req.get("op")=="jp_segments": return json.dumps(_jp_segments(req.get("text")),ensure_ascii=False)
    if req.get("op")=="jp_reading_plan": return json.dumps(_jp_reading_plan(req.get("text"),req.get("phrases"),req.get("add_blank")),ensure_ascii=False)
    if req.get("op")=="jp_original_plan": return json.dumps(_jp_original_plan(req.get("text"),req.get("phrases"),req.get("add_blank"),req.get("spans")),ensure_ascii=False)
    if req.get("op")=="worldline_probe": return json.dumps(_worldline_probe_e10d2e(),ensure_ascii=False)
    if req.get("op") in ("utau_render","utau_piano"): return json.dumps(_utau_render(req),ensure_ascii=False)
    if req.get("op") == "requirements_parse":
        from avs_dependencies_e11c import parse_requirements
        return json.dumps(parse_requirements(req.get('text')),ensure_ascii=False)
    if req.get("op") == "native_wheel_inspect":
        import platform
        from avs_dependencies_e11c import inspect_android_wheel
        if sys.platform!='android':raise ValueError('Android runtime required')
        return json.dumps(inspect_android_wheel(req.get('filename'),base64.b64decode(req.get('data'),validate=True),req.get('sha256'),platform.python_version(),platform.machine(),platform.android_ver().api_level,os.sysconf('SC_PAGE_SIZE')),ensure_ascii=False)
    if req.get("op") == "torch_candidates":
        import platform
        from avs_dependencies_e11c import torch_wheel_candidates
        if sys.platform!='android':raise ValueError('Android runtime required')
        return json.dumps(torch_wheel_candidates(req.get('files'),platform.python_version(),platform.machine(),platform.android_ver().api_level),ensure_ascii=False)
    if req.get("op") == "native_wheel_file":
        return json.dumps(_native_wheel_file(req),ensure_ascii=False)
    if req.get("op") == "dependency_discover":
        from avs_dependencies_e11c import discover
        result=discover(req.get('roots'),req.get('catalog'),req.get('releases'),'cp314-android-arm64')
        if result['state']=='draft': _lock(result['lock'])
        return json.dumps(result,ensure_ascii=False)
    if req.get("op") == "dependency_validate": return json.dumps(_dependency_e11c(req),ensure_ascii=False)
    if req.get("op") == "wizard_dependency_probe": return json.dumps(_wizard_dependency_probe_e11c(),ensure_ascii=False)
    if req.get("op") == "wizard_custom_probe": return json.dumps(_wizard_custom_probe(),ensure_ascii=False)
    if req.get("op") == "mixed_tensor_plan":
        from _avs_packaging_e11c.version import Version
        version=str(Version(req.get("numpy_version")))
        return json.dumps(execute_custom(dict(req,op="custom_plan"),_cache_dir(),_lock(req.get("lock")),plan_versions={"numpy":version}),ensure_ascii=False)
    if req.get("op") in ("custom_plan", "custom_execute"): return json.dumps(_custom_e11(req),ensure_ascii=False)
    return json.dumps(_e10b(req),ensure_ascii=False)

# E10b: bounded API-format graph interpreter and offline dependency cache.
# No third-party modules are imported or executed by these operations.
import base64
import hashlib
import io
import os
import re
import struct
import tempfile
import zipfile
import zlib
from pathlib import Path
from email.parser import BytesParser
from importlib import metadata
from avs_graph_e11c4c import (SUPPORTED, DEPENDENCIES, _int, _graph, _api_plan, _evaluate, _png, _png_pixels, _package_inventory, _normalize, _wheel_check, execute_custom)



def _unique_pairs(pairs):
    d = {}
    for k, v in pairs:
        if k in d: raise ValueError('duplicate JSON key: ' + k[:80])
        d[k] = v
    return d


















def _lock(lock):
    if not isinstance(lock,dict) or type(lock.get('schema')) is not int or lock.get('schema')!=1 or lock.get('target')!='cp314-android-arm64' or not isinstance(lock.get('packages'),list) or not 1<=len(lock['packages'])<=32: raise ValueError('expected schema 1 / target cp314-android-arm64 / 1..32 packages')
    entries={}
    for p in lock['packages']:
        if not isinstance(p,dict) or set(p)!={'name','version','filename','sha256'}: raise ValueError('invalid lock entry')
        name=_normalize(p['name']); version=p['version']; filename=p['filename']; sha=p['sha256']
        if not isinstance(version,str) or not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9.!+_-]{0,63}',version) or not isinstance(filename,str) or not re.fullmatch(r'[A-Za-z0-9_.+!-]{1,200}\.whl',filename) or not isinstance(sha,str) or not re.fullmatch(r'[a-fA-F0-9]{64}',sha): raise ValueError('invalid version, wheel filename or SHA256')
        if name in entries: raise ValueError('duplicate locked package')
        parts=filename[:-4].split('-')
        if len(parts) not in (5,6) or _normalize(parts[0])!=name or parts[1]!=version: raise ValueError('wheel identity mismatch')
        py,abi,plat=parts[-3:]
        pure=abi=='none' and plat=='any' and any(tag in ('py3','py314','cp314') for tag in py.split('.'))
        android_tags=[re.fullmatch(r'android_(\d+)_arm64_v8a',t) for t in plat.split('.')]
        import platform
        api=platform.android_ver().api_level if sys.platform=='android' else None
        native_candidate=py=='cp314' and abi=='cp314' and any(m and api is not None and int(m.group(1))<=api for m in android_tags)
        entries[name]={'name':name,'version':version,'filename':filename,'sha256':sha.lower(),'pure_candidate':pure,'android_native_candidate':native_candidate,'android_api':api,'tags': '-'.join(parts[-3:])}
    return entries


def _cache_dir():
    # This path is derived from the trusted, packaged worker, never from the request.
    return Path(__file__).resolve().parent.parent.parent.parent/'wheel-cache-e10b'


def _cached(p, root=None):
    path=(root if root is not None else _cache_dir())/(p['sha256']+'.whl')
    if not path.is_file() or path.stat().st_size>600000: return False
    return hashlib.sha256(path.read_bytes()).hexdigest()==p['sha256']




def _stage(lock, filename, raw, root=None):
    entries=_lock(lock); candidates=[p for p in entries.values() if p['filename']==filename]
    if len(candidates)!=1: raise ValueError('wheel not uniquely present in lock')
    p=candidates[0]; data=base64.b64decode(raw,validate=True); info=_wheel_check(p,data)
    root=_cache_dir() if root is None else root; root.mkdir(exist_ok=True); dst=root/(p['sha256']+'.whl')
    # Bound the private cache; no overwrite with unverified bytes, no extraction/import.
    if not _cached(p,root):
        if len(list(root.glob('*.whl')))>=64: raise ValueError('wheel cache full (64 files)')
        fd,temp=tempfile.mkstemp(dir=root,prefix='.wheel-')
        try:
            with os.fdopen(fd,'wb') as f: f.write(data); f.flush(); os.fsync(f.fileno())
            os.replace(temp,dst)
        finally:
            if os.path.exists(temp): os.unlink(temp)
    return {'ok':True,'cached':True,'installed':False,'execution_verified':False,'name':p['name'],'version':p['version'],'sha256':p['sha256'],**info}


def _e10b(req):
    op=req['op']
    if op == 'mixed_plan':
        from avs_graph_e11c4c import mixed_plan, mixed_dag_plan
        return (mixed_dag_plan if req.get('dag') is True else mixed_plan)(req.get('workflow'))
    if op == 'mixed_solid':
        from avs_graph_e11c4c import mixed_solid
        return mixed_solid(req)
    if op == 'mixed_text':
        from avs_graph_e11c4c import mixed_text
        return mixed_text(req.get('text'))
    if op in ('plan','execute'):
        graph=req.get('workflow')
        if isinstance(graph,dict) and isinstance(graph.get('nodes'),list):
            if op=='execute': raise ValueError('export API format before executing')
            return {'ok':True,'kind':'ui','runnable':False,'blocked':[{'reason':'export API format; widget/port mapping not inferred'}],'executed':False}
        plan=_api_plan(graph)
        if op=='plan': return plan
        if not plan['runnable']: raise ValueError('workflow blocked; inspect plan first')
        nodes,edges,order=_graph(graph)
        return {'ok':True,'executed':True,'outputs':_evaluate(nodes,order,True)}
    if op=='dependencies':
        entries=_lock(req.get('lock'))
        inventory={p['name']:p for p in _package_inventory(entries)}
        return {'ok':True,'target':'cp314-android-arm64','packages':[dict(p,cached=_cached(p),metadata_version=inventory[p['name']]['metadata_version'],version_matches=inventory[p['name']]['metadata_version']==p['version'],execution_verified=False,install_supported=False) for p in entries.values()]}
    if op=='stage_wheel': return _stage(req.get('lock'),req.get('filename'),req.get('data'))
    raise ValueError('unsupported operation')
# Shared JP-Extra frontend (same source on Android and Apple).
from avs_japanese_frontend343 import _jp_normalize, _jp_segments, _jp_plan, _jp_reading_plan, _jp_original_plan, _jp_katakana

# E10d2: bounded, experimental classic CV sample renderer, not OpenUtau Core.
# No extraction/execution of voicebank code. Explicit recorded MIDI pitch, fixed tempo.
import wave
import array
import math
from pathlib import PurePosixPath


def _utau_text(data):
    try: return data.decode('utf-8-sig')
    except UnicodeDecodeError: return data.decode('cp932')


def _utau_score(data,rate=24000):
    sections={}; current=None
    for line in _utau_text(data).splitlines():
        line=line.strip()
        if not line: continue
        if re.fullmatch(r'\[#[A-Za-z0-9]+\]',line):
            current=line[2:-1]
            if current in sections: raise ValueError('duplicate UST section')
            sections[current]={}
        elif current is not None and '=' in line:
            k,v=line.split('=',1)
            if k in sections[current]: raise ValueError('duplicate UST key')
            sections[current][k]=v
        elif current!='VERSION': raise ValueError('invalid UST line')
    if set(sections)-{'VERSION','SETTING','TRACKEND'}-{k for k in sections if k.isascii() and k.isdigit()}: raise ValueError('unsupported UST section')
    tempo=float(sections['SETTING']['Tempo'])
    if not 30<=tempo<=300: raise ValueError('tempo range')
    keys=sorted((k for k in sections if k.isascii() and k.isdigit()),key=int)
    if not 1<=len(keys)<=128 or [int(k) for k in keys]!=list(range(len(keys))): raise ValueError('UST note sequence')
    result=[]; ticks=0; prev=0
    for k in keys:
        n=sections[k]
        if 'Tempo' in n and float(n['Tempo'])!=tempo: raise ValueError('tempo change unsupported')
        length=int(n['Length']); midi=int(n['NoteNum']); lyric=n['Lyric']; volume=float(n.get('Intensity','100'))
        if not 1<=length<=7680 or not 24<=midi<=96 or not 0<=volume<=100 or not 1<=len(lyric)<=32: raise ValueError('invalid note')
        ticks+=length; end=round(ticks*60/tempo/480*rate)
        if end>30*rate or end<=prev: raise ValueError('song duration limit')
        result.append((lyric,midi,end-prev,volume/100)); prev=end
    return result


def _utau_options(req):
    opt=req.get('singing_options',{})
    if not isinstance(opt,dict) or set(opt)-{'vcv','curve','vibrato_depth','vibrato_hz','vibrato_tail'}: raise ValueError('invalid singing options')
    vcv=opt.get('vcv',False)
    if type(vcv) is not bool: raise ValueError('invalid VCV flag')
    def number(x,lo,hi):
        if type(x) not in (int,float) or not math.isfinite(x) or not lo<=x<=hi: raise ValueError('singing option range')
        return float(x)
    curve=opt.get('curve',[[0,0],[100,0]])
    if not isinstance(curve,list) or not 2<=len(curve)<=16: raise ValueError('pitch curve points')
    pts=[]
    for point in curve:
        if not isinstance(point,list) or len(point)!=2: raise ValueError('invalid pitch curve point')
        x=number(point[0],0,100); y=number(point[1],-200,200)
        if pts and x<=pts[-1][0]: raise ValueError('pitch points must increase')
        pts.append((x,y))
    if pts[0][0]!=0 or pts[-1][0]!=100: raise ValueError('pitch curve must cover 0 to 100 percent')
    return vcv,pts,number(opt.get('vibrato_depth',0),0,100),number(opt.get('vibrato_hz',5.5),3,8),number(opt.get('vibrato_tail',50),0,100)


def _utau_note_options(req,score,defaults):
    rows=req.get('note_options',[])
    if not isinstance(rows,list) or len(rows)>128: raise ValueError('note option count')
    result={}
    for row in rows:
        if not isinstance(row,dict) or set(row)!={'index','options','alias'}: raise ValueError('note option shape')
        i=row['index']; alias=row['alias']
        if type(i) is not int or not 0<=i<len(score) or i in result or score[i][0]=='R': raise ValueError('invalid note index')
        if not isinstance(alias,str) or len(alias)>64 or any(ord(c)<32 for c in alias): raise ValueError('invalid alias')
        result[i]=(_utau_options({'singing_options':row['options']}),alias)
    return result


def _utau_alias_candidates(lyric,prev,vcv):
    # Match exact alias first in each candidate family; kana variants only, no arbitrary transliteration.
    hira=''.join(chr(ord(c)-96) if 'ァ'<=c<='ヶ' else c for c in lyric)
    kata=_jp_katakana(lyric)
    forms=list(dict.fromkeys((lyric,hira,kata)))
    return list(dict.fromkeys(([prev+' '+v for v in forms] if vcv and prev is not None and ' ' not in lyric else [])+forms))


def _utau_vowel(lyric):
    # Exact kana/VCV alias suffix only; no guessing for arbitrary romanised lyrics.
    groups=('あかがさざただなはばぱまゃやらわぁ','いきぎしじちぢにひびぴみりぃ','うくぐすずつづぬふぶぷむゅゆるぅゔ','えけげせぜてでねへべぺめれぇ','おこごそぞとどのほぼぽもょよろをぉ','ん')
    last=lyric[-1:]
    if 'ァ'<=last<='ヶ': last=chr(ord(last)-0x60)
    for vowel,group in zip('aiueon',groups):
        if last in group:return vowel
    return None


def _utau_alias_plan(score,vcv,aliases,overrides=None):
    result=[]; prev='-'
    for i,(lyric,midi,count,vol) in enumerate(score):
        if lyric=='R':result.append('R');prev='-';continue
        override=(overrides or {}).get(i)
        candidates=[override[1]] if override and override[1] else _utau_alias_candidates(lyric,prev,override[0][0] if override else vcv)
        alias=next((x for x in candidates if x in aliases),None)
        if alias is None:raise ValueError('missing oto alias: '+ ' / '.join(candidates))
        result.append(alias);prev=_utau_vowel(lyric)
    return result


def _utau_render(req):
    root=Path(req['job_dir'])
    # Host owns this new private job directory. Never follow archive filenames onto disk.
    if not root.is_absolute() or root.is_symlink() or not root.is_dir(): raise ValueError('invalid job directory')
    for name,limit in [('score.ust',256*1024),('bank.zip',64*1024*1024)]:
        f=root/name
        if f.is_symlink() or not f.is_file() or not 0<f.stat().st_size<=limit: raise ValueError('input size')
    base=req.get('recorded_midi')
    if type(base) is not int or not 36<=base<=84: raise ValueError('recorded MIDI pitch required')
    vcv,curve,vib_depth,vib_hz,vib_tail=_utau_options(req)
    rate=48000 if req.get('op')=='utau_piano' else 24000
    score=_utau_score((root/'score.ust').read_bytes(),rate); output=array.array('h'); used=set()
    defaults=(vcv,curve,vib_depth,vib_hz,vib_tail); overrides=_utau_note_options(req,score,defaults)
    engine=req.get('engine','cv')
    if engine not in ('cv','worldline'): raise ValueError('unknown singing engine')
    worldline=_WorldlineE10d2d() if engine=='worldline' else None
    with zipfile.ZipFile(root/'bank.zip',metadata_encoding='cp932') as z:
        entries={}; total=0
        wanted={x for n in score if n[0]!='R' for v in '-aiueon' for x in _utau_alias_candidates(n[0],v,True)}
        wanted|={row[1] for row in overrides.values() if row[1]}
        for info in z.infolist():
            name=info.filename; parts=name.rstrip('/').split('/')
            if any(not x or x in ('.','..') or '\\' in x or ':' in x for x in parts) or name in entries or info.flag_bits&1 or (info.external_attr>>16)&0o170000==0o120000: raise ValueError('unsafe voicebank member')
            if info.is_dir(): continue
            total+=info.file_size
            if total>256*1024*1024 or len(entries)>=10000 or info.file_size>16*1024*1024: raise ValueError('voicebank expansion limit')
            entries[name]=info
        aliases={}
        for name,info in entries.items():
            if PurePosixPath(name).name.lower()!='oto.ini': continue
            if info.file_size>512*1024: raise ValueError('oto size')
            for line in _utau_text(z.read(info)).splitlines():
                if not line.strip(): continue
                fn,params=line.split('=',1); fields=params.split(',')
                if len(fields)!=6 or '/' in fn or '\\' in fn or not fn.lower().endswith('.wav'): raise ValueError('invalid oto')
                alias=fields[0] or fn[:-4]; path=str(PurePosixPath(name).parent/fn)
                if alias not in wanted: continue
                if alias in aliases: raise ValueError('duplicate used alias: '+alias)
                vals=tuple(float(x or '0') for x in fields[1:])
                if any(not math.isfinite(x) or abs(x)>10000 for x in vals) or path not in entries: raise ValueError('invalid oto values or WAV')
                aliases[alias]=(path,vals)
        plan=_utau_alias_plan(score,vcv,aliases,overrides)
        for i,((lyric,midi,count,volume),alias) in enumerate(zip(score,plan)):
            _,curve,vib_depth,vib_hz,vib_tail=overrides.get(i,(defaults,''))[0]
            if lyric=='R': output.extend(array.array('h',[0])*count);continue
            path,(offset,consonant,cutoff,pre,overlap)=aliases[alias]
            if worldline is None and abs(midi-base)>12: raise ValueError('pitch shift limit ±12 semitones')
            with wave.open(io.BytesIO(z.read(entries[path])),'rb') as w:
                sr=w.getframerate(); frames=w.getnframes()
                if w.getnchannels()!=1 or w.getsampwidth()!=2 or not 16000<=sr<=48000 or not 0<frames<=sr*10: raise ValueError('mono PCM16 WAV only (<=10s)')
                samples=array.array('h');samples.frombytes(w.readframes(frames))
                if len(samples)!=frames: raise ValueError('truncated PCM data')
                if sys.byteorder!='little': samples.byteswap()
            start=round(offset*sr/1000); end=round(start-cutoff*sr/1000) if cutoff<0 else len(samples)-round(cutoff*sr/1000)
            fixed=start+round(consonant*sr/1000)
            if not 0<=start<=fixed<end<=len(samples): raise ValueError('invalid oto region')
            if worldline is not None:
                output.extend(worldline.render(samples[start:end],sr,count,rate,midi,volume,curve,vib_depth,vib_hz,vib_tail));used.add(alias);continue
            # Retain the onset, loop a bounded sustained region on long notes.
            # Simple linear resampling, not a formant-preserving WORLD/Worldline engine.
            step=sr/rate*2**((midi-base)/12); period=max(1,round(sr/(440*2**((base-69)/12))))
            looplen=((end-fixed)//period)*period
            if looplen<period: raise ValueError('sustain region too short')
            fade=min(count//2,rate//100); used.add(alias)
            # Integrate the instantaneous resampling ratio; never reset phase when pitch changes.
            pos=float(start); k=0; tail_start=1-vib_tail/100
            for i in range(count):
                t=i/max(1,count-1); percent=100*t
                while k+1<len(curve)-1 and percent>curve[k+1][0]:k+=1
                x0,y0=curve[k];x1,y1=curve[k+1]
                cents=y0+(y1-y0)*(percent-x0)/(x1-x0)
                if vib_tail>0 and t>=tail_start:
                    elapsed=(t-tail_start)*count/rate
                    ramp=min(1,elapsed/.08,(1-t)*count/rate/.03)
                    cents+=vib_depth*ramp*math.sin(2*math.pi*vib_hz*elapsed)
                if abs((midi-base)*100+cents)>1500: raise ValueError('combined pitch shift limit ±15 semitones')
                if pos>=fixed+looplen: pos=fixed+(pos-fixed)%looplen
                j=int(pos); frac=pos-j; v=samples[j]*(1-frac)+samples[min(j+1,end-1)]*frac
                env=min(1,(i+1)/max(1,fade),(count-i)/max(1,fade))
                output.append(max(-32768,min(32767,round(v*volume*env))))
                pos+=step*2**(cents/1200)
    if not used: raise ValueError('score contains no sung notes')
    dest=root/'result.wav'
    with dest.open('xb') as stream:
        with wave.open(stream,'wb') as w:
            w.setparams((1,2,rate,0,'NONE','not compressed'))
            if sys.byteorder!='little': output.byteswap()
            w.writeframes(output.tobytes())
    return {'ok':True,'sample_rate':rate,'samples':len(output),'notes':len(score),'aliases':sorted(used),'vcv':vcv,'experimental':True,'engine':engine,'note_overrides':len(overrides)}


class _WorldlineE10d2d:
    """Optional upstream caller-buffer Worldline API; never loads voicebank code.
    A matching native binary must be explicitly admitted at APK build time.
    This is frame-based WORLD resynthesis, not OpenUtau.Core PhraseSynth.
    """
    def __init__(self):
        import ctypes as c
        self.c=c
        try: self.lib=c.CDLL('libworldline.so')
        except OSError as e: raise ValueError('Worldline native library could not load; rebuild the APK; no silent fallback') from e
        class Config(c.Structure):
            _fields_=[('fs',c.c_int),('hop_size',c.c_int),('fft_size',c.c_int),('f0_floor',c.c_float),('frame_ms',c.c_double)]
        self.Config=Config;D=c.POINTER(c.c_double);F=c.POINTER(c.c_float);I=c.c_int
        signatures={'F0FrameCount':(I,[I,I,c.c_double,I]),'F0':(I,[F,I,I,c.c_double,I,D]),'InitAnalysisConfig':(None,[c.POINTER(Config),I,I,I]),'WorldAnalysisF0In':(None,[c.POINTER(Config),F,I,D,I,D,D]),'WorldSynthesisSampleCount':(I,[I,c.c_double,I]),'WorldSynthesis':(I,[D,I,D,c.c_bool,I,D,c.c_bool,I,c.c_double,I,D,D,D,D,D])}
        for name,(restype,args) in signatures.items():
            fn=getattr(self.lib,name);fn.restype=restype;fn.argtypes=args
    def render(self,samples,sr,count,rate,midi,volume,curve,depth,hz,tail):
        c=self.c;lib=self.lib;fft=2048;hop=round(sr/100);width=fft//2+1;cfg=self.Config()
        if not sr//5<=len(samples)<=sr*10 or not 1<=count<=rate*8:raise ValueError('Worldline note/input length')
        lib.InitAnalysisConfig(c.byref(cfg),sr,hop,fft)
        if cfg.fs!=sr or cfg.hop_size!=hop or cfg.fft_size!=fft or not 9<=cfg.frame_ms<=11:raise ValueError('Worldline config mismatch')
        src=(c.c_float*len(samples))(*(v/32768 for v in samples));n=lib.F0FrameCount(len(samples),sr,cfg.frame_ms,0)
        if not 2<=n<=1100:raise ValueError('Worldline F0 count')
        f0=(c.c_double*n)();actual=lib.F0(src,len(src),sr,cfg.frame_ms,0,f0)
        if not 2<=actual<=n or any(not math.isfinite(v) or v<0 or v>5000 for v in f0[:actual]):raise ValueError('Worldline F0 output')
        n=actual
        sp=(c.c_double*(n*width))();ap=(c.c_double*(n*width))();lib.WorldAnalysisF0In(c.byref(cfg),src,len(src),f0,n,sp,ap)
        if any(not math.isfinite(v) or v<0 for v in sp) or any(not math.isfinite(v) or v<0 or v>1.001 for v in ap):raise ValueError('Worldline feature output')
        frames=math.ceil(count/rate*sr/hop)+2
        if not 2<=frames<=810:raise ValueError('Worldline output frames')
        sf=(c.c_double*frames)();ss=(c.c_double*(frames*width))();sa=(c.c_double*(frames*width))();k=0
        for i in range(frames):
            t=min(1,i/max(1,frames-2));j=min(n-1,round(t*(n-1)));percent=t*100
            while k+1<len(curve)-1 and percent>curve[k+1][0]:k+=1
            x,y=curve[k];xx,yy=curve[k+1];cent=y+(yy-y)*(percent-x)/(xx-x)
            elapsed=(t-(1-tail/100))*count/rate
            if tail>0 and elapsed>=0:cent+=depth*max(0,min(1,elapsed/.08,(1-t)*count/rate/.03))*math.sin(2*math.pi*hz*elapsed)
            sf[i]=440*2**((midi+cent/100-69)/12) if f0[j]>40 else 0
            c.memmove(c.byref(ss,i*width*8),c.byref(sp,j*width*8),width*8);c.memmove(c.byref(sa,i*width*8),c.byref(ap,j*width*8),width*8)
        neutral=(c.c_double*frames)(*([.5]*frames));voicing=(c.c_double*frames)(*([1.]*frames))
        size=lib.WorldSynthesisSampleCount(frames,cfg.frame_ms,sr)
        if not math.ceil(count*sr/rate)<=size<=sr*9:raise ValueError('Worldline synthesis size')
        out=(c.c_double*size)();actual=lib.WorldSynthesis(sf,frames,ss,False,width,sa,False,fft,cfg.frame_ms,sr,out,neutral,neutral,neutral,voicing)
        if actual!=size or any(not math.isfinite(v) for v in out):raise ValueError('Worldline synthesis output')
        fade=max(1,min(count//2,rate//100));result=array.array('h')
        for i in range(count):
            pos=i*sr/rate;j=int(pos);frac=pos-j;v=out[j]*(1-frac)+out[min(j+1,size-1)]*frac;env=min(1,(i+1)/fade,(count-i)/fade)
            result.append(round(max(-1,min(1,v*volume*env))*32767))
        return result


def _worldline_probe_e10d2e():
    """Real in-app execution through the same ctypes path used by piano roll."""
    rate=24000; source=array.array('h',(round(9000*(math.sin(2*math.pi*220*i/rate)+.25*math.sin(4*math.pi*220*i/rate)+.15*math.sin(6*math.pi*220*i/rate))) for i in range(rate)))
    out=_WorldlineE10d2d().render(source,rate,rate,rate,64,1,[(0,0),(100,0)],0,5.5,0)
    if len(out)!=rate:raise ValueError('Worldline probe length')
    rms=math.sqrt(sum(x*x for x in out)/len(out))/32768
    best=(-2,0)
    for lag in range(62,86):
        a=out[rate//3:rate*2//3];b=out[rate//3+lag:rate*2//3+lag]
        xx=sum(x*x for x in a);yy=sum(y*y for y in b)
        if xx and yy:best=max(best,(sum(x*y for x,y in zip(a,b))/math.sqrt(xx*yy),lag))
    pitch=rate/best[1] if best[1] else 0
    if not .0001<rms<1 or not 310<pitch<350 or best[0]<.4:raise ValueError(f'Worldline probe signal failed: rms={rms}, pitch={pitch}')
    return {'ok':True,'engine':'worldline','samples':len(out),'rms':round(rms,6),'pitch_hz':round(pitch,2),'test':'actual library; synthetic source'}


# E11: explicit, job-scoped pure-Python custom node execution. NOT a sandbox.
# Only cached, hash-locked pure wheels; no installer scripts or native extensions.


def _custom_e11(req, root=None, tensor=None):
    return execute_custom(req, _cache_dir() if root is None else root, _lock(req.get('lock')), tensor)


# Built-in source only; no user-provided code, no changes to the user's wheel cache.
def _wizard_custom_probe():
    source = """class WizardColor:
    @classmethod
    def INPUT_TYPES(cls): return {'required': {'value': ('INT',)}}
    RETURN_TYPES=('INT',)
    FUNCTION='color'
    def color(self,value): return (value,)
NODE_CLASS_MAPPINGS={'AVSWizardColor':WizardColor}
"""
    name='avswizardprobe-1.0-py3-none-any.whl'
    buf=io.BytesIO()
    with zipfile.ZipFile(buf,'w') as z:
        for path,data in {'avswizardprobe/__init__.py':source,'avswizardprobe-1.0.dist-info/METADATA':'Name: avswizardprobe\nVersion: 1.0\n','avswizardprobe-1.0.dist-info/WHEEL':'Wheel-Version: 1.0\nRoot-Is-Purelib: true\nTag: py3-none-any\n','avswizardprobe-1.0.dist-info/RECORD':''}.items():
            z.writestr(zipfile.ZipInfo(path,(2026,1,1,0,0,0)),data)
    data=buf.getvalue(); sha=hashlib.sha256(data).hexdigest()
    lock={'schema':1,'target':'cp314-android-arm64','packages':[{'name':'avswizardprobe','version':'1.0','filename':name,'sha256':sha}]}
    graph={'1':{'class_type':'AVSWizardColor','inputs':{'value':0x0c2238}},'2':{'class_type':'EmptyImage','inputs':{'width':32,'height':16,'batch_size':1,'color':['1',0]}},'3':{'class_type':'SaveImage','inputs':{'images':['2',0],'filename_prefix':'AVS wizard'}}}
    # Android's default temp directory may not be writable by apps.
    base=_cache_dir().parent; base.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='wizard-probe-',dir=base) as td:
        root=Path(td); _stage(lock,name,base64.b64encode(data).decode(),root)
        args={'lock':lock,'module':'avswizardprobe','workflow':graph}
        plan=_custom_e11(dict(args,op='custom_plan'),root)
        if plan['executed']: raise ValueError('wizard plan executed code')
        result=_custom_e11(dict(args,op='custom_execute',approved=True),root)
        if not result['executed'] or len(result['outputs'])!=1 or result['outputs'][0]['rgb']!=0x0c2238: raise ValueError('wizard custom probe mismatch')
        return {'ok':True,'executed':True,'outputs':result['outputs'],'kind':'builtin_custom_probe'}


def _dependency_e11c(req, root=None):
    from avs_dependencies_e11c import validate
    entries=_lock(req.get('lock')); infos={}
    for name,p in entries.items():
        if not _cached(p,root):raise ValueError('missing verified cached wheel: '+name)
        path=(root if root is not None else _cache_dir())/(p['sha256']+'.whl')
        infos[name]=_wheel_check(p,path.read_bytes())
    return dict(ok=True,**validate(entries,infos))


def _wizard_dependency_probe_e11c():
    # Two built-in wheels, including an actual import of the locked dependency.
    specs=[('avsdephelper','def color(value): return value\n',''),
           ('avsdepnode',"from avsdephelper import color\nclass Node:\n @classmethod\n def INPUT_TYPES(cls): return {'required': {'value': ('INT',)}}\n RETURN_TYPES=('INT',)\n FUNCTION='run'\n def run(self,value): return (color(value),)\nNODE_CLASS_MAPPINGS={'AVSDependencyColor':Node}\n",'Requires-Dist: avsdephelper>=1,<2\n')]
    lock={'schema':1,'target':'cp314-android-arm64','packages':[]}; data=[]
    for name,source,requires in specs:
        filename=name+'-1.0-py3-none-any.whl'; buf=io.BytesIO(); dist=name+'-1.0.dist-info/'
        with zipfile.ZipFile(buf,'w') as z:
            for path,value in {name+'/__init__.py':source,dist+'METADATA':'Name: '+name+'\nVersion: 1.0\nRequires-Python: >=3.10\n'+requires,dist+'WHEEL':'Wheel-Version: 1.0\nRoot-Is-Purelib: true\nTag: py3-none-any\n',dist+'RECORD':''}.items():z.writestr(path,value)
        blob=buf.getvalue();data.append((filename,blob));lock['packages'].append(dict(name=name,version='1.0',filename=filename,sha256=hashlib.sha256(blob).hexdigest()))
    # Exercise the same shared metadata resolver before the offline execution probe.
    from avs_dependencies_e11c import discover
    catalog={p['name']:['1.0'] for p in lock['packages']}
    releases={p['name']+'==1.0':{'files':[dict(filename=p['filename'],sha256=p['sha256'],size=len(blob),yanked=False,requires_python='>=3.10')],
        'requires_python':'>=3.10','requires_dist':['avsdephelper>=1,<2'] if p['name']=='avsdepnode' else []}
        for p,(_,blob) in zip(lock['packages'],data)}
    draft=discover(['avsdepnode>=1'],catalog,releases,'cp314-android-arm64')
    if draft['state']!='draft' or draft['lock']!=lock:raise ValueError('dependency discovery probe mismatch')
    lock=draft['lock']
    graph={'1':{'class_type':'AVSDependencyColor','inputs':{'value':0x0c2238}},'2':{'class_type':'EmptyImage','inputs':{'width':32,'height':16,'batch_size':1,'color':['1',0]}},'3':{'class_type':'SaveImage','inputs':{'images':['2',0],'filename_prefix':'AVS dependency wizard'}}}
    base=_cache_dir().parent;base.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='wizard-dependencies-',dir=base) as td:
        root=Path(td)
        for filename,blob in data:_stage(lock,filename,base64.b64encode(blob).decode(),root)
        resolved=_dependency_e11c({'lock':lock},root)
        if resolved['edges']['avsdepnode']!=['avsdephelper']:raise ValueError('dependency probe closure mismatch')
        result=_custom_e11(dict(op='custom_execute',approved=True,lock=lock,module='avsdepnode',workflow=graph),root)
        if not result['executed'] or result['outputs'][0]['rgb']!=0x0c2238:raise ValueError('dependency probe execution mismatch')
        return dict(ok=True,executed=True,outputs=result['outputs'],kind='builtin_dependency_probe',dependencies=resolved,discovery_tested=True)


_native_numpy_attempted=False

def _native_wheel_file(req):
    global _native_numpy_attempted
    import platform, importlib
    from avs_dependencies_e11c import inspect_native_file,extract_native_file,numpy_numeric_probe,numpy_tensor_probe
    if sys.platform!='android':raise ValueError('Android runtime required')
    inbox=Path(__file__).resolve().parent.parent.parent.parent/'native-inbox-e11c3b'
    path=Path(req.get('path','')).resolve()
    if path.parent.parent!=inbox.resolve() or path.name!='input.whl' or not path.is_file():raise ValueError('invalid adapter wheel inbox path')
    args=(req.get('filename'),req.get('sha256'),platform.python_version(),platform.machine(),platform.android_ver().api_level,os.sysconf('SC_PAGE_SIZE'))
    if req.get('execute') is not True:return inspect_native_file(path,*args)
    if req.get('approved') is not True:raise ValueError('explicit native code approval required')
    # Never import native wheels into the UI process. Same app UID, not a sandbox.
    with open('/proc/self/cmdline','rb') as proc:
        process=proc.read(512).split(b'\0',1)[0]
    if not process.endswith(b':avs_native_e11c4'):raise ValueError('dedicated native worker required')
    if _native_numpy_attempted or 'numpy' in sys.modules:raise ValueError('one native trial per worker process')
    dest=path.parent/'installed'
    report=extract_native_file(path,dest,*args)
    _native_numpy_attempted=True
    sys.path.insert(0,str(dest));importlib.invalidate_caches()
    try:
        np=importlib.import_module('numpy')
        if not Path(np.__file__).resolve().is_relative_to(dest.resolve()):raise ValueError('NumPy import origin mismatch')
        from _avs_packaging_e11c.version import Version
        if Version(np.__version__)!=Version(report['version']):raise ValueError('NumPy import version mismatch')
        report.update(numpy_numeric_probe(np));report['tensor_probe']=numpy_tensor_probe(np)
        from avs_dependencies_e11c import ImageTensorE11c4b
        tensor=ImageTensorE11c4b(np,'numpy')
        if req.get('tensor_wizard') is True:
            report.update(_wizard_tensor_e11c4b(tensor))
        elif 'tensor_workflow' in req:
            trial=req['tensor_workflow']
            if not isinstance(trial,dict) or trial.get('approved') is not True:raise ValueError('explicit custom code approval required')
            if 'numpy_version' in trial and Version(trial['numpy_version'])!=Version(np.__version__):raise ValueError('NumPy planned version mismatch')
            report.update(_custom_e11(dict(trial,op='custom_execute'),tensor=tensor))
        if report.get('comfy_tensor_nodes_verified'):report['tensor_probe']['comfy_tensor_nodes_verified']=True
        return report
    finally:
        sys.path.remove(str(dest));importlib.invalidate_caches()


def _wizard_tensor_e11c4b(tensor):
    # Trusted built-in source; same wheel execution path as externally approved custom nodes.
    source="""class CropAndScale:
    @classmethod
    def INPUT_TYPES(cls):return {'required':{'image':('IMAGE',)}}
    RETURN_TYPES=('IMAGE',)
    FUNCTION='run'
    def run(self,image):
        return (image[:,:,1:3,:]*0.5,)
NODE_CLASS_MAPPINGS={'AVSCropAndScale':CropAndScale}
"""
    with tempfile.TemporaryDirectory() as tmp:
        root=Path(tmp); name='avstensorprobe'; version='1.0'; filename=name+'-1.0-py3-none-any.whl'; buf=io.BytesIO()
        with zipfile.ZipFile(buf,'w') as z:
            for key,value in {name+'/__init__.py':source,name+'-1.0.dist-info/METADATA':f'Name: {name}\nVersion: 1.0\nRequires-Dist: {tensor.name}>=1\n',name+'-1.0.dist-info/WHEEL':'Wheel-Version: 1.0\nRoot-Is-Purelib: true\nTag: py3-none-any\n',name+'-1.0.dist-info/RECORD':''}.items():z.writestr(key,value)
        data=buf.getvalue(); sha=hashlib.sha256(data).hexdigest(); (root/(sha+'.whl')).write_bytes(data)
        lock={'schema':1,'target':'cp314-android-arm64','packages':[{'name':name,'version':version,'filename':filename,'sha256':sha}]}
        graph={'1':{'class_type':'EmptyImage','inputs':{'width':4,'height':2,'batch_size':1,'color':0xff8040}},'2':{'class_type':'AVSCropAndScale','inputs':{'image':['1',0]}},'3':{'class_type':'SaveImage','inputs':{'images':['2',0],'filename_prefix':'AVS tensor trial'}}}
        result=_custom_e11({'op':'custom_execute','approved':True,'lock':lock,'module':name,'workflow':graph},root,tensor)
        out=result['outputs'][0];expected=_png_pixels(2,2,bytes([128,64,32])*4)
        if out['width']!=2 or out['height']!=2 or base64.b64decode(out['png'])!=expected:raise ValueError('tensor custom graph pixel verification failed')
        return result

# E12d: fixed model-free workload. No imports of custom wheels, no model residency.
def _benchmark_peak_rss_e12d():
    try:
        if sys.platform in ('linux','android'):
            with open('/proc/self/status',encoding='ascii') as f:
                for line in f:
                    if line.startswith('VmHWM:'):
                        a=line.split()
                        if len(a)==3 and a[2]=='kB' and int(a[1])>0:
                            return int(a[1])*1024,'proc VmHWM (process peak RSS)'
        elif sys.platform=='win32':
            import ctypes as c
            from ctypes import wintypes as w
            class Counters(c.Structure):
                _fields_=[('cb',w.DWORD),('PageFaultCount',w.DWORD)]+[(k,c.c_size_t) for k in ('PeakWorkingSetSize','WorkingSetSize','QuotaPeakPagedPoolUsage','QuotaPagedPoolUsage','QuotaPeakNonPagedPoolUsage','QuotaNonPagedPoolUsage','PagefileUsage','PeakPagefileUsage')]
            k=c.WinDLL('kernel32');p=c.WinDLL('psapi');k.GetCurrentProcess.restype=w.HANDLE
            p.GetProcessMemoryInfo.argtypes=[w.HANDLE,c.POINTER(Counters),w.DWORD];p.GetProcessMemoryInfo.restype=w.BOOL
            r=Counters();r.cb=c.sizeof(r)
            if p.GetProcessMemoryInfo(k.GetCurrentProcess(),c.byref(r),r.cb) and r.PeakWorkingSetSize>0:
                return int(r.PeakWorkingSetSize),'Windows PeakWorkingSetSize'
    except (OSError,ValueError,ImportError,AttributeError):pass
    return None,None


def _benchmark_energy_e12d(root='/sys/class/powercap'):
    # Read-only CPU package counters; not process energy, not total system/GPU power.
    # Do not enable counters, change permissions or estimate missing samples.
    if sys.platform!='linux':return None
    try:
        base=Path(root);zones=sorted(p for p in base.glob('intel-rapl:*') if re.fullmatch(r'intel-rapl:\d+',p.name))
        if not zones:zones=sorted(p for p in (base/'intel-rapl').glob('intel-rapl:*') if re.fullmatch(r'intel-rapl:\d+',p.name))
        if not zones:return None
        result={}
        for p in zones:
            name=(p/'name').read_text().strip()
            if not re.fullmatch(r'package-\d+',name):continue
            value=int((p/'energy_uj').read_text());limit=int((p/'max_energy_range_uj').read_text())
            if name in result or not 0<=value<limit: return None
            result[name]=(value,limit)
        return result or None
    except (OSError,ValueError):return None


def _benchmark_delta_e12d(a,b):
    # Ambiguous wrap or reset is not a measured delta. Never synthesize a value.
    if not a or not b or a.keys()!=b.keys():return None
    if any(a[k][1]!=b[k][1] or b[k][0]<a[k][0] for k in a):return None
    d=sum(b[k][0]-a[k][0] for k in a)
    return d/1e6 if d>0 else None


def benchmark_e12d(backend,version=None):
    import time,platform,math
    if backend not in ('python-cpu','numpy-cpu','torch-cpu','torch-cuda'):raise ValueError('unknown benchmark backend')
    n=128;iterations=4;trials=3
    # Small exact integer-valued matrices represented as float32 for tensor backends.
    av=[[float((i+k)%7-3) for k in range(n)] for i in range(n)]
    bv=[[float((k+2*j)%5-2) for j in range(n)] for k in range(n)]
    expected=[[sum(((i+k)%7-3)*((k+2*j)%5-2) for k in range(n%35)) for j in range(n)] for i in range(n)]
    # A full 35-element period has sum zero (coprime periods, zero means).
    sync=lambda:None;allocated=reserved=None;device='CPU';threads='1 requested';gpu=False
    if backend=='python-cpu':
        version=platform.python_version();bt=list(zip(*bv))
        def multiply():return [[sum(x*y for x,y in zip(row,col)) for col in bt] for row in av]
        def verify(c):return c==expected
    else:
        import importlib
        for key in ('OMP_NUM_THREADS','OPENBLAS_NUM_THREADS','MKL_NUM_THREADS','BLIS_NUM_THREADS','VECLIB_MAXIMUM_THREADS','NUMEXPR_NUM_THREADS'):os.environ[key]='1'
        name=backend.split('-')[0];m=importlib.import_module(name)
        if version is not None and m.__version__!=version:raise ValueError('benchmark runtime version mismatch')
        version=m.__version__
        if name=='numpy':
            a=m.asarray(av,dtype=m.float32);b=m.asarray(bv,dtype=m.float32);out=m.empty((n,n),dtype=m.float32);exp=m.asarray(expected,dtype=m.float32)
            def multiply():return m.matmul(a,b,out=out)
            def verify(c):return bool(m.array_equal(c,exp))
        else:
            m.set_num_threads(1)
            if backend=='torch-cuda':
                if not m.version.cuda or not m.cuda.is_available() or m.cuda.device_count()<1:raise ValueError('CUDA PyTorch runtime/device unavailable; no CPU fallback')
                gpu=True;device=m.cuda.get_device_name(0);dev='cuda:0';sync=lambda:m.cuda.synchronize(0)
                m.cuda.reset_peak_memory_stats(0);m.set_float32_matmul_precision('highest');m.backends.cuda.matmul.allow_tf32=False
            else:dev='cpu'
            a=m.tensor(av,dtype=m.float32,device=dev);b=m.tensor(bv,dtype=m.float32,device=dev);out=m.empty((n,n),dtype=m.float32,device=dev);exp=m.tensor(expected,dtype=m.float32,device='cpu')
            def multiply():return m.mm(a,b,out=out)
            def verify(c):return str(c.device).split(':')[0]==dev.split(':')[0] and bool(m.equal(c.cpu(),exp))
    warm=multiply();sync()
    if not verify(warm):raise ValueError('benchmark warmup numeric mismatch')
    samples=[];energy=[];cpu_seconds=0.0
    for _ in range(trials):
        sync();e0=_benchmark_energy_e12d() if not gpu else None;cpu0=time.process_time();t0=time.perf_counter_ns()
        for _ in range(iterations):c=multiply()
        sync();ns=time.perf_counter_ns()-t0;cpu_seconds+=time.process_time()-cpu0;e1=_benchmark_energy_e12d() if not gpu else None
        if ns<=0 or not verify(c):raise ValueError('benchmark numeric/timing mismatch')
        samples.append(ns/1e6/iterations);energy.append(_benchmark_delta_e12d(e0,e1))
    if gpu:
        allocated=int(m.cuda.max_memory_allocated(0));reserved=int(m.cuda.max_memory_reserved(0))
        if not 0<allocated<=reserved:raise ValueError('CUDA allocator measurement invalid')
    peak,source=_benchmark_peak_rss_e12d();joules=sum(energy) if all(v is not None for v in energy) else None
    return dict(ok=True,executed=True,verified=True,workload='matmul128-v1',backend=backend,version=version,device=device,threads=threads,platform=sys.platform,architecture=platform.machine(),iterations=iterations,samples_ms=samples,median_ms=sorted(samples)[1],cpu_seconds=cpu_seconds,rss_peak_bytes=peak,rss_source=source,vram_peak_allocated_bytes=allocated,vram_peak_reserved_bytes=reserved,energy_joules=joules,energy_scope='Linux CPU package counters; 12 timed multiplies, other processes included' if joules is not None else None)
