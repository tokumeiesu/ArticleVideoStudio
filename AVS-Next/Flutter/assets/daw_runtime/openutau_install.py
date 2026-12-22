"""Port of StudioAudioSetupR141ifix8.InstallOpenUtauAsync.
Reuse the original manager, private host and verified bundle contract.
No singer model download or synthesis claim.
"""
import json, math, os, pathlib, runpy, re, struct, subprocess, sys, tempfile, wave
P=pathlib.Path(__file__).resolve().parent
M=runpy.run_path(str(P/'OpenUtauR129e/manage.py'))
COMMIT='a60ca5830b9064556157245d4bf8f5920d93e5f8'

def require_sung_wav817(result):
    # List/exit status alone cannot catch an unavailable native WORLDLINE library.
    worker=M['worker']
    info=worker.wav_info(result)
    if info['frames']<info['rate']//4 or info['frames']>info['rate']*4:
        raise ValueError('OpenUtau synthesis probe duration invalid')
    with wave.open(str(result),'rb') as f:
        peak=max((abs(x[0]) for x in struct.iter_unpack('<h',f.readframes(info['frames']))),default=0)
    if peak<64:raise ValueError('OpenUtau synthesis probe returned no audible signal')
    return info

def probe_mac817(exe,private):
    worker=M['worker']
    bank=private/'Singers'/'avs-synthesis-fixture'
    bank.mkdir()
    (bank/'character.txt').write_text('name=AVS generated setup fixture\n',encoding='utf-8-sig')
    (bank/'oto.ini').write_text('a.wav=- あ,0,30,-450,50,10\na.wav=あ,0,30,-450,50,10\n',encoding='utf-8-sig')
    with wave.open(str(bank/'a.wav'),'wb') as f:
        f.setparams((1,2,44100,0,'NONE','not compressed'))
        f.writeframes(b''.join(struct.pack('<h',round(10000*math.sin(2*math.pi*261.6256*n/44100))) for n in range(44100)))
    registry=private/'synthesis-registry.json'
    subprocess.run([str(exe),str(private),'--list',str(registry)],cwd=private,stdin=subprocess.DEVNULL,check=True,timeout=60)
    row=worker.base.load(registry)
    singers=[r for r in row['singers'] if r['name']=='AVS generated setup fixture']
    if len(singers)!=1:raise ValueError('OpenUtau synthetic setup singer missing')
    phones=[p for p in row['phonemizers'] if p.endswith('.DefaultPhonemizer')]
    if len(phones)!=1:raise ValueError('OpenUtau default phonemizer missing')
    score={'schema':1,'ppq':480,'tempos':[{'tick':0,'usPerQuarter':500000}],
           'notes':[{'id':1,'start':0,'duration':960,'pitch':60,'velocity':100,'channel':0,'program':0}]}
    config={'schema':1,'singer':singers[0]['id'],'phonemizer':phones[0],'source':'AVS local generated fixture',
            'license':'Generated for this local test','lyrics':[{'noteId':1,'lyric':'あ','alias':''}],'expressions':[]}
    ustx=private/'synthesis.ustx';result=private/'synthesis.wav'
    worker.base.save_json(ustx,worker.convert(score,config))
    subprocess.run([str(exe),str(private),str(ustx),str(result)],cwd=private,stdin=subprocess.DEVNULL,check=True,timeout=90)
    return require_sung_wav817(result)


def probe(bundle,private):
    private.mkdir();(private/'Singers').mkdir();result=private/'list.json'
    exe=bundle/'host'/('AvsOpenUtauHost.exe' if os.name=='nt' else 'AvsOpenUtauHost')
    subprocess.run([str(exe),str(private),'--list',str(result)],cwd=private,stdin=subprocess.DEVNULL,check=True,timeout=60)
    data=json.loads(result.read_text(encoding='utf8'))
    if not isinstance(data.get('phonemizers'),list) or not data['phonemizers']:raise ValueError('OpenUtau phonemizer probe failed')
    if sys.platform=='darwin':probe_mac817(exe,private)

def install(root,rid):
    if M['rid']()!=rid:raise ValueError('OpenUtau ABI mismatch')
    root.mkdir(parents=True,exist_ok=True);M['worker'].plain(root)
    target=root/'openutau';receipt=root/'receipt.json'
    if target.exists() or receipt.exists():
        if not target.is_dir() or not receipt.is_file() or receipt.is_symlink():raise ValueError('Incomplete OpenUtau environment; no overwrite')
        row=json.loads(receipt.read_text(encoding='utf8'))
        if row.get('commit')!=COMMIT or row.get('rid')!=rid or not re.fullmatch('[0-9a-f]{64}',row.get('manifestSha256','')):raise ValueError('OpenUtau receipt mismatch')
        M['worker'].verify(target,row['manifestSha256']);M['require_host'](target)
        with tempfile.TemporaryDirectory(prefix='.probe-',dir=root) as tmp:probe(target,pathlib.Path(tmp)/'private')
        return
    # Build and probe inside staging before publishing; the legacy manager also
    # verifies all copied files. The external lease is held by Flutter.
    with tempfile.TemporaryDirectory(prefix='.stage-',dir=root) as tmp:
        temp=pathlib.Path(tmp);profile=temp/'profile';profile.mkdir()
        os.environ['AVS_OPENUTAU_BUILD_LOG']=str(root/'publish.log')
        print('Building OpenUtau 0.1.565',flush=True)
        row=M['build'](temp/'build',COMMIT)
        sha=row['manifestSha256'];candidate=pathlib.Path(row['candidate'])
        if row['commit']!=COMMIT or row['rid']!=rid or candidate!=temp/'build'/'candidate':raise ValueError('OpenUtau build identity mismatch')
        M['install'](candidate,profile,sha);stage=profile/'openutau'
        M['worker'].verify(stage,sha);probe(stage,temp/'private')
        saved=temp/'receipt.json';saved.write_text(json.dumps({'commit':COMMIT,'rid':rid,'manifestSha256':sha}),encoding='utf8')
        stage.rename(target)
        try:saved.rename(receipt)
        except BaseException:target.rename(stage);raise
    print('OpenUtau host and isolated WORLDLINE synthesis probe passed' if sys.platform=='darwin' else
          'OpenUtau host probe succeeded; singer and synthesis not verified',flush=True)
def teto(root,rid):
    # The legacy voicebank staging code needs zipfile.metadata_encoding (3.11+).
    if sys.version_info<(3,11):raise RuntimeError('Teto voicebank installation requires Python 3.11 or newer')
    install(root,rid)
    legacy=runpy.run_path(str(P/'OpenUtauR141c2/voicebanks.py'))
    base=json.loads((root/'receipt.json').read_text(encoding='utf8'))['manifestSha256']
    receipt=root/'teto-receipt.json'
    if receipt.exists():
        row=json.loads(receipt.read_text(encoding='utf8'))
        sha=row['manifestSha256']
        if not re.fullmatch('[0-9a-f]{64}',sha) or row['baseManifestSha256']!=base or row['source']!=legacy['TETO'] or row['license']!=legacy['TERMS']:raise ValueError('Teto receipt mismatch')
        bundle=root/'openutau-voices'/sha/'bundle'
    else:
        print('Preparing official Teto UTAU voicebank',flush=True)
        row=legacy['stage'](root,base,legacy['TETO'],legacy['TERMS'])
        sha=row['manifestSha256'];bundle=root/'openutau-voices'/sha/'bundle'
    M['worker'].verify(bundle,sha);M['require_host'](bundle)
    with tempfile.TemporaryDirectory(prefix='.singer-probe-',dir=root) as tmp:
        result=M['worker'].run(bundle,sha,'openutau-list',bundle,pathlib.Path(tmp)/'out',None)
        registry=result['registry']
        if not registry['singers'] or not registry['phonemizers']:raise ValueError('Teto singer registry probe failed')
        if not receipt.exists():
            saved=pathlib.Path(tmp)/'receipt.json';saved.write_text(json.dumps(row,ensure_ascii=False),encoding='utf8');saved.rename(receipt)
    print('Teto singer registry verified; actual singing and speech untested',flush=True)
def custom593(root,rid,request):
    M['worker'].plain(request)
    if request.stat().st_size>16384:raise ValueError('voicebank request size')
    data=json.loads(request.read_text(encoding='utf8'))
    if set(data)!={'archive','source','license','encoding'} or not all(isinstance(v,str) for v in data.values()):raise ValueError('voicebank request format')
    if any(not data[k].strip() or len(data[k])>1024 or any(ord(c)<32 for c in data[k]) for k in ('source','license')):raise ValueError('invalid source or license')
    install(root,rid)
    legacy=runpy.run_path(str(P/'OpenUtauR141c2/voicebanks.py'))
    base=json.loads((root/'receipt.json').read_text(encoding='utf8'))['manifestSha256']
    row=legacy['stage'](root,base,data['source'],data['license'],pathlib.Path(data['archive']),data['encoding'],reuse=True)
    sha=row['manifestSha256'];dest=root/'openutau-voices'/sha;bundle=dest/'bundle'
    with tempfile.TemporaryDirectory(prefix='.custom-probe-',dir=root) as tmp:
        registry=M['worker'].run(bundle,sha,'openutau-list',bundle,pathlib.Path(tmp)/'out',None)['registry']
        if not registry['singers'] or not registry['phonemizers']:raise ValueError('custom singer registry empty')
        receipt={**row,'registry':registry,'status':'registry-verified'}
        # Publish only after the existing real host lists the singer.
        path=dest/'custom593.json';M['worker'].plain(dest)
        with tempfile.NamedTemporaryFile(mode='w',encoding='utf8',dir=dest,delete=False) as f:
            pending=pathlib.Path(f.name);json.dump(receipt,f,ensure_ascii=False);f.flush();os.fsync(f.fileno())
        try:os.replace(pending,path)
        finally:pending.unlink(missing_ok=True)
    print('Custom Classic UTAU registry verified',flush=True)

# A host upgrade must not alter a model's original sealed identity. Publish
# separately, after a real registry probe. A failed build leaves all old bundles
# and receipts intact; the caller may still use the verified original host.
CAP596='host/avs-batch595.txt'
def _checked596(bundle,sha):
    manifest=M['worker'].verify(bundle,sha);M['require_host'](bundle)
    if CAP596 not in manifest['files']:raise ValueError('batch host capability missing')
    return manifest

def _receipt596(path):
    M['worker'].plain(path)
    if path.stat().st_size>65536:raise ValueError('upgrade receipt size')
    return json.loads(path.read_text(encoding='utf8'))

def _write596(path,value):
    with path.open('x',encoding='utf8') as f:
        json.dump(value,f,ensure_ascii=False);f.flush();os.fsync(f.fileno())

def upgrade596(root,rid,source_sha):
    if M['rid']()!=rid or not re.fullmatch('[0-9a-f]{64}',source_sha):raise ValueError('upgrade identity')
    base=_receipt596(root/'receipt.json');base_sha=base['manifestSha256']
    if base.get('commit')!=COMMIT or base.get('rid')!=rid:raise ValueError('base receipt identity')
    original=root/'openutau-voices'/source_sha/'bundle'
    source=M['worker'].verify(original,source_sha);M['require_host'](original)
    if CAP596 in source['files']:return {'path':str(original),'sha':source_sha,'source':source_sha}
    store=root/'batch-host596';store.mkdir(exist_ok=True);M['worker'].plain(store)
    derived=store/('voice-'+source_sha)
    if derived.exists():
        row=_receipt596(derived/'receipt.json')
        if row.get('source')!=source_sha or row.get('rid')!=rid or row.get('commit')!=COMMIT:raise ValueError('derived receipt identity')
        manifest=_checked596(derived/'bundle',row['sha'])
        if {k:v for k,v in manifest['files'].items() if k.startswith('voicebanks/')}!={k:v for k,v in source['files'].items() if k.startswith('voicebanks/')}:raise ValueError('derived voicebank differs')
        return {'path':str(derived/'bundle'),'sha':row['sha'],'source':source_sha}
    host=root/'openutau';manifest=M['worker'].verify(host,base_sha);M['require_host'](host)
    if CAP596 not in manifest['files']:
        saved=store/'host'
        if saved.exists():
            row=_receipt596(saved/'receipt.json')
            if row.get('rid')!=rid or row.get('commit')!=COMMIT:raise ValueError('upgrade host receipt identity')
            host=saved/'bundle';_checked596(host,row['sha'])
        else:
            # No implicit OS package installation. Missing build tools are an
            # advisory failure; retry after setup or the next app launch.
            with tempfile.TemporaryDirectory(prefix='.host-build-',dir=store) as tmp:
                stage=pathlib.Path(tmp);os.environ['AVS_OPENUTAU_BUILD_LOG']=str(root/'publish596.log')
                print('Building OpenUtau batch host 595',flush=True)
                row=M['build'](stage/'build',COMMIT);candidate=pathlib.Path(row['candidate'])
                if row['commit']!=COMMIT or row['rid']!=rid or candidate!=stage/'build'/'candidate':raise ValueError('upgrade build identity')
                sha=row['manifestSha256'];_checked596(candidate,sha);probe(candidate,stage/'probe')
                publish=stage/'publish';publish.mkdir();candidate.rename(publish/'bundle')
                _write596(publish/'receipt.json',{'sha':sha,'rid':rid,'commit':COMMIT});publish.rename(saved)
            host=saved/'bundle'
    with tempfile.TemporaryDirectory(prefix='.voice-build-',dir=store) as tmp:
        stage=pathlib.Path(tmp);publish=stage/'publish';publish.mkdir();bundle=publish/'bundle';bundle.mkdir()
        for name,src in [('host',host/'host'),('voicebanks',original/'voicebanks')]:
            dest=bundle/name;dest.mkdir();M['copy_reviewed'](src,dest,voice=name=='voicebanks')
        sha=M['worker'].seal(bundle);manifest=_checked596(bundle,sha)
        if {k:v for k,v in manifest['files'].items() if k.startswith('voicebanks/')}!={k:v for k,v in source['files'].items() if k.startswith('voicebanks/')}:raise ValueError('copied voicebank differs')
        registry=M['worker'].run(bundle,sha,'openutau-list',bundle,stage/'probe',None)['registry']
        if not registry['singers'] or not registry['phonemizers']:raise ValueError('upgraded singer registry empty')
        # Preserve IDs and all phonemizer choices that existed in the original.
        old=M['worker'].run(original,source_sha,'openutau-list',original,stage/'old-probe',None)['registry']
        if not {v['id'] for v in old['singers']}<={v['id'] for v in registry['singers']} or not set(old['phonemizers'])<=set(registry['phonemizers']):raise ValueError('upgrade registry incompatible')
        _write596(publish/'receipt.json',{'sha':sha,'source':source_sha,'rid':rid,'commit':COMMIT});publish.rename(derived)
    return {'path':str(derived/'bundle'),'sha':sha,'source':source_sha}

if __name__=='__main__':
    root=pathlib.Path(sys.argv[1]).resolve();rid=sys.argv[2]
    if len(sys.argv)==4 and sys.argv[3]=='teto':teto(root,rid)
    elif len(sys.argv)==5 and sys.argv[3]=='custom593':custom593(root,rid,pathlib.Path(sys.argv[4]))
    elif len(sys.argv)==5 and sys.argv[3]=='upgrade596':print(json.dumps(upgrade596(root,rid,sys.argv[4]),ensure_ascii=False),flush=True)
    elif len(sys.argv)==3:install(root,rid)
    else:raise ValueError('Unknown installer mode')
