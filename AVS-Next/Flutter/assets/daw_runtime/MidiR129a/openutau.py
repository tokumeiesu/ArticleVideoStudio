"""Verified private OpenUtau worker. No fallback to synthetic test voice."""
import argparse, ctypes, hashlib, importlib.util, json, os, pathlib, platform, shutil, stat, subprocess, sys, tempfile, time, wave
P=pathlib.Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('avs_ou_score',P.parent/'MidiR128/worker.py');conv=importlib.util.module_from_spec(spec);spec.loader.exec_module(conv)
base=conv.base
sys.path.insert(0,str(P))
import expression as exp

def convert(d,c):
    base.fields(c,'schema singer phonemizer source license lyrics expressions')
    rows=exp.validate(c['expressions'],d)
    result=conv.convert(d,{k:v for k,v in c.items() if k!='expressions'})
    for n,u in zip(sorted(d['notes'],key=lambda n:(n['start'],n['id'])),result['voice_parts'][0]['notes']):
        # Match mobile WORLDLINE's per-note volume expression. The DAW
        # supplies MIDI velocity on both paths; do not change oto velocity.
        intensity=max(1,min(100,round(n['velocity']*100/127)))
        u['phoneme_expressions'].append(dict(index=0,abbr='vol',value=intensity))
        e=rows.get(n['id'])
        if not exp.active(e):continue
        ms=1000*(base.seconds(d,n['start']+n['duration'])-base.seconds(d,n['start']))
        if any(p['cents'] for p in exp.points(e)):
            u['pitch']=dict(data=[dict(x=ms*p['at']/1000,y=p['cents']/10,shape='l') for p in exp.points(e)],snap_first=False)
        if e['depthCents'] and e['lengthPercent']:
            u['vibrato'].update(length=e['lengthPercent'],period=e['periodMs'],depth=e['depthCents'])
    return result

MAX_FILES=20000;MAX_BYTES=8*1024**3

def plain(p):
    for x in (p,*p.parents):
        st=x.lstat()
        if stat.S_ISLNK(st.st_mode) or getattr(st,'st_file_attributes',0)&0x400:raise ValueError('link/reparse point: '+str(x))

def cancel_probe809(cancel_file):
    if cancel_file is not None and cancel_file.exists():
        raise InterruptedError('OpenUtau job cancelled')

def hashfile(p,cancel_file=None):
    h=hashlib.sha256()
    with p.open('rb') as f:
        for block in iter(lambda:f.read(1024*1024),b''):
            cancel_probe809(cancel_file);h.update(block)
    return h.hexdigest()

def walk_error(e):raise e

def tree(root,cancel_file=None):
    plain(root);rows={};total=0;fold=set()
    if {p.name for p in root.iterdir()}-{"host","voicebanks","manifest.json"}:raise ValueError("unexpected bundle entry")
    for folder in ('host','voicebanks'):
        top=root/folder;plain(top)
        if not top.is_dir():raise ValueError('missing '+folder)
        for path,dirs,files in os.walk(top,followlinks=False,onerror=walk_error):
            for n in sorted(dirs+files):
                cancel_probe809(cancel_file)
                p=pathlib.Path(path)/n;plain(p);rel=p.relative_to(root).as_posix()
                if rel.casefold() in fold or any(c in n for c in '\\:*?"<>|') or n.endswith((' ','.')):raise ValueError('nonportable path')
                fold.add(rel.casefold())
                if p.is_dir():continue
                if not p.is_file():raise ValueError('not a regular file')
                size=p.stat().st_size;total+=size
                if len(rows)>=MAX_FILES or total>MAX_BYTES:raise ValueError('bundle limit')
                rows[rel]=dict(bytes=size,sha256=hashfile(p,cancel_file))
    return dict(schema=1,engine='OpenUtau 0.1.565',files=rows)

def seal(root):
    m=tree(root);p=root/'manifest.json';base.save_json(p,m);return hashfile(p)

def verify(root,expected,cancel_file=None):
    cancel_probe809(cancel_file)
    p=root/'manifest.json';plain(p)
    if len(expected)!=64 or hashfile(p,cancel_file)!=expected.lower():raise ValueError('reviewed bundle manifest SHA-256 mismatch')
    data=base.load(p)
    if data!=tree(root,cancel_file):raise ValueError('runtime or voicebank contents changed')
    return data

def wav_info(p):
    plain(p)
    with wave.open(str(p),'rb') as w:
        n=w.getnframes();channels=w.getnchannels();rate=w.getframerate()
        if w.getsampwidth()!=2 or w.getcomptype()!='NONE' or channels not in (1,2) or rate not in (22050,24000,32000,44100,48000) or not 0<n<=rate*620:raise ValueError('unexpected WAV format or length')
        remaining=n;signal=False
        while remaining:
            k=min(8192,remaining);b=w.readframes(k)
            if len(b)!=k*channels*2:raise ValueError('truncated WAV')
            signal|=any(b);remaining-=k
        if not signal:raise ValueError('silent output')
    return dict(frames=n,rate=rate,channels=channels,sha256=hashfile(p))

# Legacy AVS 0.1.565 host builds omitted the upstream native runtime files.
OU_COMMIT='a60ca5830b9064556157245d4bf8f5920d93e5f8'
OU_REMOTE='https://github.com/openutau/OpenUtau.git'
OU_NATIVE='runtimes/win-x64/native/worldline.dll'

def native_cache(root):
    root.mkdir(parents=True,exist_ok=True);plain(root)
    dll=root/'worldline.dll';receipt=root/'source.json'
    if dll.is_file() and receipt.is_file():
        plain(dll);plain(receipt)
        try:r=json.loads(receipt.read_text(encoding='utf-8'))
        except (OSError,ValueError):r=None
        if r==dict(commit=OU_COMMIT,path=OU_NATIVE,sha256=hashfile(dll)) and dll.stat().st_size>1024:
            return dll
        print('Worldline native cache integrity failed; retrieving reviewed source again',flush=True)
    # Use the same upstream pinned commit as the installed managed host. No GitHub API or arbitrary DLL site.
    print('OpenUtau: acquiring matching official Worldline native library',flush=True)
    with tempfile.TemporaryDirectory(prefix='ou-',dir=root,ignore_cleanup_errors=True) as td:
        repo=pathlib.Path(td)
        def git(*args):
            return subprocess.check_output(['git','-C',str(repo),'-c','protocol.file.allow=never',*args],stdin=subprocess.DEVNULL,stderr=subprocess.STDOUT,timeout=300)
        git('init','-q');git('remote','add','origin',OU_REMOTE);git('config','remote.origin.promisor','true');git('config','remote.origin.partialclonefilter','blob:none');git('fetch','--depth=1','--filter=blob:none','--no-tags','origin','refs/tags/0.1.565')
        actual=git('rev-parse','FETCH_HEAD^{commit}').decode().strip()
        if actual!=OU_COMMIT:raise ValueError('OpenUtau source commit mismatch')
        blob=git('show',OU_COMMIT+':'+OU_NATIVE)
        if not blob.startswith(b'MZ') or not 1024<len(blob)<32*1024*1024:raise ValueError('invalid Worldline native library')
        stage=repo/'worldline.dll';stage.write_bytes(blob)
        # Verify exact Git blob content from the pinned tree (including the Git object header).
        oid=git('rev-parse',OU_COMMIT+':'+OU_NATIVE).decode().strip()
        if git('hash-object',str(stage)).decode().strip()!=oid:raise ValueError('Worldline Git blob mismatch')
        record=dict(commit=OU_COMMIT,path=OU_NATIVE,sha256=hashfile(stage))
        sr=repo/'source.json';sr.write_text(json.dumps(record),encoding='utf-8')
        os.replace(stage,dll);os.replace(sr,receipt)
    return dll

def repair_host(root,manifest,expected,cache,fetch=native_cache):
    # Do not mutate/reseal approved host or voicebanks. Cache a separate verified host only for legacy builds.
    original=root/'host'
    if (original/'worldline.dll').is_file():return original
    if platform.machine().lower() not in ('amd64','x86_64'):raise ValueError('Legacy Worldline repair currently supports Windows x64 only')
    dll=fetch(cache/'native');plain(dll)
    repaired=cache/expected[:24];host=repaired/'host'
    files={k[len('host/'):]:v for k,v in manifest['files'].items() if k.startswith('host/')}
    def check(candidate):
        plain(candidate);actual={}
        for f in candidate.rglob('*'):
            plain(f)
            if f.is_file():actual[f.relative_to(candidate).as_posix()]=f
        if set(actual)!=set(files)|{'worldline.dll'}:raise ValueError('repaired host file list mismatch')
        for k,r in files.items():
            if actual[k].stat().st_size!=r['bytes'] or hashfile(actual[k])!=r['sha256']:raise ValueError('repaired host integrity failed: '+k)
        if hashfile(actual['worldline.dll'])!=hashfile(dll):raise ValueError('repaired Worldline integrity failed')
    if host.is_dir():
        try:check(host);return host
        except (OSError,ValueError):
            plain(repaired);repaired.rename(repaired.with_name(repaired.name+'-invalid-'+__import__('uuid').uuid4().hex[:8]))
    cache.mkdir(parents=True,exist_ok=True);plain(cache)
    with tempfile.TemporaryDirectory(prefix='host-',dir=cache,ignore_cleanup_errors=True) as td:
        stage=pathlib.Path(td)/'bundle';stage.mkdir()
        shutil.copytree(original,stage/'host');shutil.copyfile(dll,stage/'host'/'worldline.dll')
        check(stage/'host');stage.rename(repaired)
    return host

def check_worldline(host):
    # On Windows this distinguishes a missing library from missing VC++/other native dependencies before render.
    dll=host/'worldline.dll'
    try:
        with os.add_dll_directory(str(host)):
            lib=ctypes.WinDLL(str(dll))
            required=("F0","DecodeMgc","DecodeBap","WorldSynthesis","Resample","PhraseSynthNew","PhraseSynthDelete","PhraseSynthAddRequest","PhraseSynthSetCurves","PhraseSynthSynth")
            missing=[name for name in required if not hasattr(lib,name)]
            if missing:raise RuntimeError("Worldline DLL exports missing: "+", ".join(missing)+" / "+str(dll))
    except OSError as e:
        raise RuntimeError('Worldline DLL load failed: '+str(dll)+' / '+str(e)+' / Microsoft Visual C++ Redistributable x64: https://aka.ms/vc14/vc_redist.x64.exe') from e

def diagnostic_summary(*paths):
    parts=[]
    for path in paths:
        if not path.is_file():continue
        with path.open('rb') as f:
            head=f.read(16384)
            f.seek(0,2);size=f.tell();tail=b''
            if size>len(head):f.seek(max(len(head),size-8192));tail=f.read(8192)
        text=(head+(b'\n...[middle omitted]...\n'+tail if tail else b'')).decode('utf-8',errors='replace')
        lines=[line.strip() for line in text.splitlines() if line.strip() and not line.lstrip().startswith('at ')]
        causes=[line for line in lines if any(key in line.lower() for key in ('exception:', 'exception was', 'dllnotfound','entrypointnotfound','error:', 'failed','avs_root_cause'))]
        summary='\n'.join(dict.fromkeys(causes+lines[:8]))[:4000]
        if summary:parts.append(path.name+': '+summary)
    return '\n'.join(parts) or 'No subprocess diagnostic text'

def prepare_private_cache(data):
    # Older reviewed apphosts set CachePath but do not create it before WORLDLINE writes.
    cache=data/'Cache';cache.mkdir(exist_ok=True)
    if cache.is_symlink() or not cache.is_dir():raise ValueError('Unsafe private OpenUtau Cache')
    plain(cache)
    with tempfile.NamedTemporaryFile(prefix='.avs-write-test-',dir=cache) as f:f.write(b'AVS');f.flush()
    return cache

# Song jobs reuse one private singer tree and the renderer's phrase cache. The
# verified installed bundle remains untouched. Cross-process lock covers the host.
import contextlib, time, re

def copy_banks373(root,m,banks,cancel_file=None):
    for rel,record in m['files'].items():
        if not rel.startswith('voicebanks/'):continue
        cancel_probe809(cancel_file)
        dest=banks/pathlib.PurePosixPath(rel).relative_to('voicebanks');dest.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(root/rel,dest)
        if dest.stat().st_size!=record['bytes'] or hashfile(dest,cancel_file)!=record['sha256']:raise ValueError('voicebank copy mismatch')

def bank_inventory373(banks,m,cancel_file=None):
    result={}
    for rel,record in m['files'].items():
        if not rel.startswith('voicebanks/'):continue
        cancel_probe809(cancel_file)
        p=banks/pathlib.PurePosixPath(rel).relative_to('voicebanks');plain(p);st=p.stat()
        if not p.is_file() or st.st_size!=record['bytes']:raise ValueError('private singer file mismatch')
        result[rel]=[st.st_size,st.st_mtime_ns]
    return result

@contextlib.contextmanager
def lock373(path,cancel_file=None):
    cancel_probe809(cancel_file)
    path.parent.mkdir(parents=True,exist_ok=True);plain(path.parent)
    if path.exists():plain(path)
    with path.open('a+b') as f:
        if f.tell()==0:f.write(b'0');f.flush()
        f.seek(0)
        if os.name=='nt':
            import msvcrt
            deadline=time.monotonic()+120
            while True:
                cancel_probe809(cancel_file)
                try:msvcrt.locking(f.fileno(),msvcrt.LK_NBLCK,1);break
                except OSError:
                    if time.monotonic()>deadline:raise TimeoutError('歌声キャッシュ使用中')
                    time.sleep(.1)
        else:
            import fcntl
            if cancel_file is None:fcntl.flock(f,fcntl.LOCK_EX)
            else:
                deadline=time.monotonic()+120
                while True:
                    cancel_probe809(cancel_file)
                    try:fcntl.flock(f,fcntl.LOCK_EX|fcntl.LOCK_NB);break
                    except BlockingIOError:
                        if time.monotonic()>deadline:raise TimeoutError('OpenUtau singer cache is busy')
                        time.sleep(.1)
        try:
            cancel_probe809(cancel_file)
            yield
        finally:
            f.seek(0)
            if os.name=='nt':msvcrt.locking(f.fileno(),msvcrt.LK_UNLCK,1)
            else:fcntl.flock(f,fcntl.LOCK_UN)

def trim_cache373(cache,limit=256*1024**2):
    if not cache.is_dir():return
    plain(cache);rows=[]
    for p in cache.rglob('*'):
        plain(p)
        if p.is_file():
            st=p.stat();rows.append((st.st_mtime_ns,st.st_size,p))
    total=sum(x[1] for x in rows)
    for _,size,p in sorted(rows):
        if total<=limit:break
        try:p.unlink();total-=size
        except OSError:pass

def cleanup_legacy373(root,age=3600):
    # Only GUID-named song scratch jobs created by 03.72; never installed banks,
    # projects, speech jobs, or any path containing links/reparse points.
    if not root.is_dir():return 0
    plain(root);removed=0
    for job in root.iterdir():
        if not re.fullmatch(r'song-[0-9a-f]{32}',job.name) or not job.is_dir():continue
        try:
            plain(job)
            if time.time()-job.stat().st_mtime<age:continue
            if not (job/'plan.json').is_file():continue
            entries=list(job.rglob('*'))
            for p in entries:plain(p)
            if any(time.time()-p.stat().st_mtime<age for p in entries):continue
            removed+=sum(p.stat().st_size for p in entries if p.is_file())
            shutil.rmtree(job)
        except (OSError,ValueError):continue
    return removed

@contextlib.contextmanager
def song_session373(root,expected,cache,cancel_file=None):
    cancel_probe809(cancel_file)
    root=root.absolute();cache=cache.absolute();cache.mkdir(parents=True,exist_ok=True);plain(cache)
    with lock373(cache/'session.lock',cancel_file):
        m=verify(root,expected,cancel_file)
        # Bundle hash is checked before using it as a directory component.
        shared=cache/expected.lower();shared.mkdir(exist_ok=True);plain(shared)
        data=shared/'data';receipt=shared/'singers.json';banks=data/'Singers'
        valid=False
        if receipt.is_file() and banks.is_dir():
            try:
                plain(receipt);valid=base.load(receipt)==bank_inventory373(banks,m,cancel_file)
                if valid:
                    # Reject unexpected singer files. The renderer can write caches
                    # only outside Singers; changes trigger a fresh private tree.
                    wanted={pathlib.PurePosixPath(k).relative_to('voicebanks').as_posix() for k in m['files'] if k.startswith('voicebanks/')}
                    actual=set()
                    for p in banks.rglob('*'):
                        cancel_probe809(cancel_file);plain(p)
                        if p.is_file():actual.add(p.relative_to(banks).as_posix())
                    valid=actual==wanted
            except InterruptedError:raise
            except (OSError,ValueError):valid=False
        if not valid:
            cancel_probe809(cancel_file)
            if data.exists():
                plain(data)
                for p in data.rglob('*'):plain(p)
                shutil.rmtree(data)
            receipt.unlink(missing_ok=True)
            needed=sum(v['bytes'] for k,v in m['files'].items() if k.startswith('voicebanks/'))
            if shutil.disk_usage(shared).free<needed+128*1024**2:raise OSError('歌声音源準備に必要な空き容量: '+str((needed+128*1024**2)//1024**2)+' MiB')
            try:
                banks.mkdir(parents=True);copy_banks373(root,m,banks,cancel_file)
                cancel_probe809(cancel_file)
                base.save_json(receipt,bank_inventory373(banks,m,cancel_file))
            except BaseException:
                shutil.rmtree(data,ignore_errors=True);receipt.unlink(missing_ok=True);raise
        prepare_private_cache(data);trim_cache373(data/'Cache')
        if shutil.disk_usage(shared).free<64*1024**2:raise OSError('歌声合成に最低64 MiBの空き容量が必要です')
        cancel_probe809(cancel_file)
        try:yield (m,data),shared
        finally:trim_cache373(data/'Cache')

def run(root,expected,mode,inp,out,extra,session=None,cancel_file=None):
    root=root.absolute();m=verify(root,expected) if session is None else session[0]
    exe=root/'host'/('AvsOpenUtauHost.exe' if os.name=='nt' else 'AvsOpenUtauHost')
    if exe.relative_to(root).as_posix() not in m['files']:raise ValueError('reviewed native apphost missing')
    if mode=='openutau-render' and os.name=='nt':
        # Next uses only the reviewed complete bundle; no implicit Git download or external cache.
        host=root/'host'
        if not (host/'worldline.dll').is_file():raise ValueError('Complete reviewed Windows OpenUtau bundle with worldline.dll required')
        check_worldline(host);exe=host/exe.name
    out.mkdir()
    if session is None:
        data=out/'private-data';data.mkdir();banks=data/'Singers';banks.mkdir()
        prepare_private_cache(data)
        copy_banks373(root,m,banks)
    else:
        data=session[1];prepare_private_cache(data)
    if mode=='openutau-render':
        d=base.load(inp);c=base.load(extra);project=convert(d,c);score=out/'vocal.ustx';base.save_json(score,project);arg=str(score);result=out/'singing.wav'
    else:arg='--list';result=out/'registry.json'
    # Verify again just before spawning. Trusted local directory; not a sandbox against concurrent malicious replacement.
    if session is None:verify(root,expected)
    with (out/'core.stdout.log').open('xb') as stdout,(out/'core.stderr.log').open('xb') as stderr:
        args=[str(exe),str(data),arg,str(result)]
        with subprocess.Popen(args,cwd=out,stdin=subprocess.DEVNULL,stdout=stdout,stderr=stderr) as p:
            try:
                deadline=time.monotonic()+540
                while p.poll() is None:
                    if cancel_file is not None and cancel_file.exists():raise InterruptedError('歌唱処理を中止しました')
                    remaining=deadline-time.monotonic()
                    if remaining<=0:raise subprocess.TimeoutExpired(args,540)
                    try:p.wait(timeout=min(.2,remaining))
                    except subprocess.TimeoutExpired:pass
            except BaseException:
                if p.poll() is None:
                    p.terminate()
                    try:p.wait(timeout=2)
                    except subprocess.TimeoutExpired:p.kill();p.wait()
                raise
    if p.returncode:
        # Never discard the first exception lines. A short summary is separate from the full files.
        detail=diagnostic_summary(out/'core.stderr.log',out/'core.stdout.log')
        (out/'core.failure.txt').write_text(detail,encoding='utf-8')
        raise RuntimeError('OpenUtau Core exit '+str(p.returncode)+'; '+detail+'; full logs: '+str(out/'core.stderr.log'))
    if mode=='openutau-render':receipt=dict(schema=1,engine='OpenUtau 0.1.565',bundleManifestSha256=expected.lower(),scoreSha256=base.digest(d),expressions=c['expressions'],source=c['source'],license=c['license'],singer=c['singer'],phonemizer=c['phonemizer'],wav=wav_info(result))
    else:
        registry=base.load(result);base.fields(registry,'singers phonemizers')
        if not isinstance(registry['singers'],list) or not isinstance(registry['phonemizers'],list) or len(registry['singers'])>1024 or len(registry['phonemizers'])>1024:raise ValueError('registry size')
        for row in registry['singers']:
            base.fields(row,'id name')
            if any(not isinstance(row[k],str) or len(row[k])>1024 for k in ('id','name')):raise ValueError('invalid singer registry')
        if any(not isinstance(x,str) or len(x)>1024 for x in registry['phonemizers']):raise ValueError('invalid phonemizer registry')
        receipt=dict(schema=1,bundleManifestSha256=expected.lower(),registry=registry)
    base.save_json(out/'receipt.json',receipt);return receipt

def batch_capable595(session):
    return 'host/avs-batch595.txt' in session[0]['files']

def render_batch595(root,expected,jobs,session,work,cancel_file=None):
    """Launch one reviewed native host for multiple private USTX derivatives.
    Each receipt is published only after its actual WAV has been validated.
    A failed session remains an error; completed phrases may be cached by caller.
    """
    if not batch_capable595(session) or not 1<=len(jobs)<=1024:raise ValueError('batch host required')
    if cancel_file is not None and cancel_file.exists():raise InterruptedError('歌唱処理を中止しました')
    root=root.absolute();exe=root/'host'/('AvsOpenUtauHost.exe' if os.name=='nt' else 'AvsOpenUtauHost')
    if exe.relative_to(root).as_posix() not in session[0]['files']:raise ValueError('reviewed native apphost missing')
    if os.name=='nt':check_worldline(root/'host')
    data=session[1];prepare_private_cache(data)
    rows=[];prepared=[]
    for score,target,settings in jobs:
        target.mkdir();d=base.load(score);c=base.load(settings)
        path=target/'vocal.ustx';base.save_json(path,convert(d,c));result=target/'singing.wav'
        rows.append([str(path.absolute()),str(result.absolute())]);prepared.append((target,result,d,c))
    request=work/'native-batch595.json';base.save_json(request,rows)
    args=[str(exe),str(data),'--batch595',str(request)]
    with (work/'batch595.stdout.log').open('xb') as stdout,(work/'batch595.stderr.log').open('xb') as stderr:
        with subprocess.Popen(args,cwd=work,stdin=subprocess.DEVNULL,stdout=stdout,stderr=stderr) as process:
            try:
                deadline=time.monotonic()+1500
                pending=list(prepared)
                while True:
                    if cancel_file is not None and cancel_file.exists():raise InterruptedError('歌唱処理を中止しました')
                    exited=process.poll() is not None
                    # The native renderer atomically renames each completed WAV.
                    for item in pending[:]:
                        target,result,d,c=item
                        if not result.is_file():continue
                        info=wav_info(result)
                        receipt=dict(schema=1,engine='OpenUtau 0.1.565',bundleManifestSha256=expected.lower(),scoreSha256=base.digest(d),expressions=c['expressions'],source=c['source'],license=c['license'],singer=c['singer'],phonemizer=c['phonemizer'],wav=info)
                        base.save_json(target/'receipt.json',receipt);pending.remove(item)
                    if exited:break
                    if time.monotonic()>=deadline:raise subprocess.TimeoutExpired(args,1500)
                    try:process.wait(timeout=.2)
                    except subprocess.TimeoutExpired:pass
                if process.returncode or pending:
                    raise RuntimeError('OpenUtau batch exit '+str(process.returncode)+'; '+diagnostic_summary(work/'batch595.stderr.log',work/'batch595.stdout.log'))
            except BaseException:
                if process.poll() is None:
                    process.terminate()
                    try:process.wait(timeout=2)
                    except subprocess.TimeoutExpired:process.kill();process.wait()
                raise

def main():
    p=argparse.ArgumentParser();p.add_argument('mode',choices=['seal','openutau-render','openutau-list','openutau-project']);p.add_argument('input',type=pathlib.Path);p.add_argument('output',type=pathlib.Path,nargs='?');p.add_argument('--extra',type=pathlib.Path);p.add_argument('--runtime',type=pathlib.Path);p.add_argument('--sha256');a=p.parse_args()
    if a.mode=='seal':print(seal(a.input.absolute()));return
    if a.mode=='openutau-project':
        if not a.extra or not a.output:raise ValueError('missing arguments')
        d=base.load(a.input);c=base.load(a.extra);base.save_json(a.output,convert(d,c));print(json.dumps(dict(scoreSha256=base.digest(d),expressions=c['expressions'],notes=len(d['notes'])),ensure_ascii=False));return
    if not a.runtime or not a.sha256 or not a.output or (a.mode=='openutau-render' and not a.extra):raise ValueError('missing arguments')
    print(json.dumps(run(a.runtime,a.sha256,a.mode,a.input.absolute(),a.output.absolute(),a.extra),ensure_ascii=False))
if __name__=='__main__':
    try:main()
    except Exception as e:print(str(e),file=sys.stderr);sys.exit(1)
