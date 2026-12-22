"""Verified app-owned VOICEVOX execution; no server or network access.
Reuse the exact legacy worker and 253 install inventory.
"""
import json, os, pathlib, runpy, sys, subprocess, wave
HERE=pathlib.Path(__file__).parent
M=runpy.run_path(str(HERE/'runtime_install.py'))

def installed(root):
    target=root/M['VOICE_TAG']
    if target.is_symlink() or not target.is_dir():raise ValueError('VOICEVOX environment not installed')
    plan=json.loads((target/'upstream.json').read_text(encoding='utf8'))
    if not isinstance(plan,list) or len(plan)!=4:raise ValueError('VOICEVOX receipt invalid')
    identity=M['H']['hashlib'].sha256(json.dumps(plan,separators=(',',':')).encode()).hexdigest()
    manifest=M['verify'](target,identity,'manifest.json')
    if manifest!=target/'voicevox/manifest.json':raise ValueError('Unexpected manifest')
    return target,manifest

def run(root,job,mode,gpu605=False):
    target,manifest=installed(root)
    P=runpy.run_path(str(HERE/'voice_pack433.py'))
    entries=P['entries'](root,target)
    pack=None
    if mode.startswith('pack:'):
        pack=int(mode.split(':')[1]);sha,name=P['PACKS'][pack]
        if pack==0:
            (job/'voices.json').write_text(json.dumps(entries[0][2],ensure_ascii=False),encoding='utf8');return
        prior=next((e for e in entries if e[0]==root/'packs433'/f'{pack}.vvm'),None)
        if prior is not None and P['digest'](prior[0])==sha:return
        directory=root/'packs433';directory.mkdir(exist_ok=True);dest=directory/f'{pack}.vvm'
        if directory.is_symlink() or dest.is_symlink():raise ValueError('VVM pack path')
        if dest.exists() and P['digest'](dest)!=sha:raise ValueError('Invalid cached VVM')
        print(f'{pack}.vvm 取得中',flush=True)
        M['fetch'](f'https://github.com/VOICEVOX/voicevox_vvm/releases/download/0.16.4/{pack}.vvm',sha,dest)
        e=P['entry'](root,pack,False)
        if e is None or any(x[3]&e[3] for x in entries):raise ValueError('VVM style conflict')
        entries.append(e);sid=min(e[3]);(job/'request.json').write_text(json.dumps({'schema':1,'lines':[{'styleId':sid,'text':'こんにちは。'}],'speed':1,'pitch':0,'intonation':1,'volume':1,'gapMs':0},ensure_ascii=False),encoding='utf8')
        print(f'{pack}.vvm 合成検査',flush=True)
    elif mode=='voices':
        rows=[row for e in entries for row in e[2]]
        (job/'voices.json').write_text(json.dumps(rows,ensure_ascii=False),encoding='utf8');return
    elif mode=='singing_voices':
        worker=runpy.run_path(str(HERE/'voice_worker.py'))
        rows=worker['singing_choices592'](worker['singing_registry592'](entries))
        (job/'voices.json').write_text(json.dumps(rows,ensure_ascii=False),encoding='utf8');return
    elif mode not in ('synthesize','singing_score'):raise ValueError('Unknown voice operation')
    requested={x['styleId'] for x in json.loads((job/'request.json').read_text(encoding='utf8'))['lines']}
    if mode=='singing_score':
        worker=runpy.run_path(str(HERE/'voice_worker.py'));registry=worker['singing_registry592'](entries)
        paths={registry[k][2] for row in worker['singing_choices592'](registry) if row['id'] in requested for k in (row['id'],row['teacher'])}
    else:paths={e[0] for e in entries if e[3]&requested}
    runpy.run_path(str(HERE/'inference_budget.py'))['advisory']('speech',sum(p.stat().st_size for p in paths))
    onnx605=None
    if gpu605:
        if mode not in ('synthesize','singing_score') or json.loads((job/'request.json').read_text(encoding='utf8'))['schema']!=2:raise ValueError('GPU sidecar is only for score generation')
        onnx605=M['verified_voice_gpu605'](root,root.name)
        # Linux dynamic loader reads LD_LIBRARY_PATH at process start. After
        # full verification restart the same PID, not an unowned subprocess.
        if os.name!='nt' and os.environ.get('AVS_VOICE_GPU605_REEXEC')!='1':
            env={k:v for k,v in os.environ.items() if k.upper() in ('SYSTEMROOT','WINDIR','LANG','LC_ALL')};env['LD_LIBRARY_PATH']=str(onnx605.parent);env['AVS_VOICE_GPU605_REEXEC']='1'
            os.execve(sys.executable,[sys.executable,'-I','-X','utf8','-S','-B','-u',str(HERE/'voice_run.py'),str(root),str(job),mode,'--gpu605'],env)
    home=job/'home';home.mkdir()
    env={k:v for k,v in os.environ.items() if k.upper() in ('SYSTEMROOT','WINDIR','LANG','LC_ALL')}
    env.update({k:str(home) for k in ('HOME','USERPROFILE','LOCALAPPDATA','APPDATA','TEMP','TMP','TMPDIR')})
    env['PATH']=str(pathlib.Path(sys.executable).parent)+os.pathsep+(env.get('SYSTEMROOT','C:/Windows')+'/System32' if os.name=='nt' else '/usr/bin:/bin')
    # Run in this process to allow cancellation by the Dart owner, not an orphan subprocess.
    # Python interpreter was launched with -I -S -B; only the verified site is added.
    if onnx605 is not None and os.name!='nt':env['LD_LIBRARY_PATH']=str(onnx605.parent)
    os.environ.clear();os.environ.update(env)
    sys.path.insert(0,str(target/'site'))
    worker=runpy.run_path(str(HERE/'voice_worker.py'))
    if mode=='singing_score':worker['native_song592'](target,job,entries,onnx605=onnx605,force_gpu605=gpu605)
    else:worker['run'](target,job,M['digest'](manifest),stream_notes=json.loads((job/'request.json').read_text(encoding='utf8'))['schema']==2,pack_entries=entries,onnx605=onnx605,force_gpu605=gpu605)
    result=json.loads((job/'result.json').read_text(encoding='utf8'))
    if gpu605 and result.get('backend605')!='GPU':raise ValueError('GPU inference proof missing')
    wav=job/'dialogue.wav'
    with wave.open(str(wav),'rb') as w:
        if (w.getnchannels(),w.getsampwidth(),w.getframerate())!=(1,2,24000) or w.getnframes()<=0 or w.getnframes()!=result['samples']:raise ValueError('Synthesis PCM mismatch')
    if result['sha256']!=M['digest'](wav):raise ValueError('Synthesis hash mismatch')
    if pack is not None:
        p=root/'packs433'/f'{pack}.vvm';receipt=p.with_suffix('.ready');tmp=receipt.with_suffix('.tmp')
        tmp.write_text(P['PACKS'][pack][0]+':'+str(p.stat().st_size)+':'+str(p.stat().st_mtime_ns),encoding='utf-8');tmp.replace(receipt)
if __name__=='__main__':run(pathlib.Path(sys.argv[1]),pathlib.Path(sys.argv[2]),sys.argv[3],gpu605=sys.argv[4:]==['--gpu605'])
