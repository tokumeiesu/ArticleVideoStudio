"""Build-time preparation only: real pinned OpenUtau Core/Builtin + legacy WORLDLINE.
Does not advertise an installed Flutter runtime. No code is fetched on the phone.
"""
import argparse, hashlib, importlib.util, json, os, pathlib, shutil, stat, subprocess, sys, tempfile
ROOT=pathlib.Path(__file__).resolve().parents[1]
ANDROID=ROOT/'Adapters/Android/BuildSupport'; IOS=ROOT/'Adapters/iOS/BuildSupport'
CORE='70382fb81b4357df6d37a30d8d12e9684843fda6'; WORLD='c71fdb65a1d25521fcbdfbb108e51fb276c9159e'
# URL contract is imported from the existing mobile setup receipt, not inferred from a redirect.
BANK_URL=__import__('re').search(r"const _url='([^']+)';",(ROOT/'Flutter/lib/bundled_teto_preparation.dart').read_text(encoding='utf8'))[1]

def load(name,path):
    spec=importlib.util.spec_from_file_location(name,path);m=importlib.util.module_from_spec(spec)
    prior=sys.dont_write_bytecode;sys.dont_write_bytecode=True
    try:spec.loader.exec_module(m);return m
    finally:sys.dont_write_bytecode=prior

def sha(path):
    with path.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()

def plain(path):
    for p in (path,*path.parents):
        s=p.lstat()
        if stat.S_ISLNK(s.st_mode) or getattr(s,'st_file_attributes',0)&0x400:raise ValueError('Linked preparation path: '+str(p))

def inventory(root):
    plain(root);out={}
    for p in sorted(root.rglob('*')):
        plain(p)
        if p.is_dir():continue
        if not p.is_file():raise ValueError('Not a regular artifact: '+str(p))
        rel=p.relative_to(root).as_posix()
        if rel!='receipt.json':out[rel]=sha(p)
    return out

def verify(root,target):
    plain(root/'receipt.json');r=json.loads((root/'receipt.json').read_text(encoding='utf8'))
    if set(r)!={'schema','target','coreCommit','worldlineCommit','runtimeVerified','status','files'} or r['schema']!=1 or r['target']!=target or r['coreCommit']!=CORE or r['worldlineCommit']!=WORLD or r['runtimeVerified'] is not False or r['status']!='PREPARED_NOT_FLUTTER_HOSTED':raise ValueError('Invalid OpenUtau preparation receipt')
    if r['files']!=inventory(root):raise ValueError('OpenUtau preparation hash mismatch')
    expected={'managed/OpenUtau.Core.dll','managed/OpenUtau.Plugin.Builtin.dll','NOTICE-WORLDLINE.txt','LICENSE-OPENUTAU.txt','avs_openutau311.h'}
    expected|={'native/libavs_mobwl.so'} if target=='android' else {'native/avs_mobwl.framework/avs_mobwl','native/avs_mobwl.framework/Info.plist'}
    if expected-set(r['files']) or any((root/p).stat().st_size==0 for p in expected):raise ValueError('OpenUtau preparation missing essential files')
    return r

def android_tools():
    sdk=pathlib.Path(os.environ.get('ANDROID_SDK_ROOT') or os.environ.get('ANDROID_HOME') or '')
    ndk=pathlib.Path(os.environ.get('ANDROID_NDK_HOME') or os.environ.get('ANDROID_NDK_ROOT') or sdk/'ndk/28.2.13676358')
    jdk=pathlib.Path(os.environ.get('JAVA_HOME') or '')
    suffix='.exe' if os.name=='nt' else ''
    candidates=list((ndk/'toolchains/llvm/prebuilt').glob('*/bin/llvm-readelf'+suffix))
    if not sdk.is_absolute() or not (sdk/'platforms').is_dir() or not (ndk/'build/cmake/android.toolchain.cmake').is_file() or len(candidates)!=1 or not jdk.is_absolute() or not (jdk/'bin'/('java'+suffix)).is_file():raise RuntimeError('Android SDK / NDK / Java SDK missing; use Universal Manager SDK preparation')
    return sdk,ndk,jdk,candidates[0]

def android_prepare(scratch,out):
    sdk,ndk,jdk,readelf=android_tools();dotnet=shutil.which('dotnet')
    if not dotnet:raise RuntimeError('.NET 10 Android workload required')
    legacy=load('mobile_core311',ANDROID/'Prepare-OpenUtauMobile-E10d2g.py');tree=scratch/'source'
    previous=os.environ.get('ANDROID_NDK_HOME');os.environ['ANDROID_NDK_HOME']=str(ndk)
    try:legacy.prepare(tree,readelf,sdk)
    finally:
        if previous is None:os.environ.pop('ANDROID_NDK_HOME',None)
        else:os.environ['ANDROID_NDK_HOME']=previous
    record=json.loads((tree/'avs-mobile-receipt.json').read_text());native=tree/'avs-native/arm64-v8a/libavs_mobwl.so'
    builder=load('worldline311',ANDROID/'Build-MobileWorldline-Fix12.py')
    if record['commit']!=CORE or record['legacy_source_commit']!=WORLD or builder.verify(readelf,native)!=record['packaged_sha256']:raise ValueError('Legacy source/native receipt mismatch')
    managed=out/'managed';managed.mkdir();project=tree/'OpenUtau.Plugin.Builtin/OpenUtau.Plugin.Builtin.csproj'
    subprocess.run([dotnet,'build',str(project),'-c','Release','-f','net10.0-android','-r','android-arm64','-o',str(managed),'-p:CopyLocalLockFileAssemblies=true','-p:PublishTrimmed=false','-p:AndroidEnableMarshalMethods=false','-p:AndroidSdkDirectory='+str(sdk),'-p:JavaSdkDirectory='+str(jdk)],cwd=tree,check=True,timeout=1800)
    (out/'native').mkdir();shutil.copy2(native,out/'native/libavs_mobwl.so');shutil.copy2(tree/'avs-native/NOTICE-MobileWorldline.txt',out/'NOTICE-WORLDLINE.txt');shutil.copy2(tree/'LICENSE.txt',out/'LICENSE-OPENUTAU.txt')

def ios_prepare(scratch,out,archive_cache=None):
    if sys.platform!='darwin':raise RuntimeError('iOS preparation requires macOS/Xcode; cross-build not implemented')
    if not shutil.which('dotnet'):raise RuntimeError('.NET 10 iOS workload required')
    legacy=load('ios_openutau311',IOS/'Prepare-OpenUtauIos384.py');tree=scratch/'source'
    legacy.auto_prepare(tree,scratch/'cache',archive_cache=archive_cache);legacy.verify(tree)
    managed=out/'managed';managed.mkdir()
    for p in (tree/'avs-managed').rglob('*.dll'):
        dest=managed/p.name
        if dest.exists():raise ValueError('Duplicate managed assembly '+p.name)
        shutil.copy2(p,dest)
    (out/'native').mkdir();shutil.copytree(tree/'avs-native/avs_mobwl.framework',out/'native/avs_mobwl.framework');shutil.copy2(tree/'NOTICE-WORLDLINE.txt',out/'NOTICE-WORLDLINE.txt');shutil.copy2(tree/'LICENSE.txt',out/'LICENSE-OPENUTAU.txt')

def prepare(target,dest,archive_cache=None):
    if target not in ('android','ios'):raise ValueError('Mobile target required')
    dest=dest.absolute();dest.parent.mkdir(parents=True,exist_ok=True);plain(dest.parent)
    if dest.exists() or dest.is_symlink():return verify(dest,target)
    with tempfile.TemporaryDirectory(prefix='avs-ou311-',dir=dest.parent) as td:
        scratch=pathlib.Path(td);out=scratch/'prepared';out.mkdir()
        if target=='ios' and archive_cache is not None:ios_prepare(scratch,out,archive_cache=archive_cache)
        else:(android_prepare if target=='android' else ios_prepare)(scratch,out)
        shutil.copy2(ANDROID/'MobileCoreE10d2g/avs_openutau311.h',out/'avs_openutau311.h')
        r=dict(schema=1,target=target,coreCommit=CORE,worldlineCommit=WORLD,runtimeVerified=False,status='PREPARED_NOT_FLUTTER_HOSTED',files=inventory(out))
        (out/'receipt.json').write_text(json.dumps(r,indent=2)+'\n',encoding='utf8');verify(out,target)
        if dest.exists() or dest.is_symlink():raise ValueError('Preparation destination changed')
        out.rename(dest)
    return verify(dest,target)

def stage_bank(archive,receipt,root):
    """Reuse the actual 00.310 data admission to create a private Classic singer tree."""
    archive=archive.absolute();receipt=receipt.absolute();plain(archive);plain(receipt)
    if not archive.is_file() or not receipt.is_file() or not 0<archive.stat().st_size<=1024**3 or not 0<receipt.stat().st_size<=8192:raise ValueError('Bank receipt/archive limit')
    r=json.loads(receipt.read_text(encoding='utf8'));digest=sha(archive)
    if r.get('source')!=BANK_URL or r.get('sha256')!=digest:raise ValueError('Official bank receipt mismatch')
    root=root.absolute();root.mkdir(parents=True,exist_ok=True);plain(root);singers=root/'Singers';singers.mkdir(exist_ok=True);plain(singers)
    dest=singers/('teto-'+digest[:24]);m=load('teto_bank311',ROOT/'Flutter/assets/embedded_python/mobile_teto281.py')
    if dest.exists() or dest.is_symlink():
        plain(dest);m.inspect_bank(archive,dest,verify_tree=True)
        if sha(archive)!=digest:raise ValueError('Bank changed during verification')
        return dest
    # Keep temporary directories outside Singers so scanning cannot register partial data.
    with tempfile.TemporaryDirectory(prefix='avs-bank311-',dir=root) as td:
        temp=pathlib.Path(td)/'bank';temp.mkdir();m.inspect_bank(archive,temp);m.inspect_bank(archive,temp,verify_tree=True)
        if sha(archive)!=digest or dest.exists() or dest.is_symlink():raise ValueError('Bank changed during preparation')
        temp.rename(dest)
    return dest

def plan_from_midi(score,track,channel):
    """Convert Next DAW score to the exact legacy mobile plan (fixed 120 BPM).
    Rests count towards the 128-segment limit. No time stretch or synthetic audio.
    """
    from fractions import Fraction
    import unicodedata
    if type(track) is not int or type(channel) is not int or track<0:raise ValueError('Track/channel')
    folder=ROOT/'Flutter/assets/daw_runtime'
    bridge=load('score_bridge311',folder/'score_bridge.py');worker=load('score_validate311',folder/'MidiR121/worker.py')
    legacy,settings=bridge.vocal(score,track,channel,{})
    worker.validate(legacy)
    lyrics={x['noteId']:x['lyric'] for x in settings['lyrics']}
    def tick(t):
        seconds=Fraction(0);at=0;us=legacy['tempos'][0]['usPerQuarter']
        for tempo in legacy['tempos'][1:]:
            if tempo['tick']>t:break
            seconds+=Fraction((tempo['tick']-at)*us,legacy['ppq']*1000000);at=tempo['tick'];us=tempo['usPerQuarter']
        seconds+=Fraction((t-at)*us,legacy['ppq']*1000000)
        if seconds>30:raise ValueError('30-second vocal limit')
        return int(seconds*960+Fraction(1,2)) # Foundation MidpointRounding.AwayFromZero
    out=[];source_end=0;end=0
    def add(length,pitch,lyric,intensity):
        if not 1<=length<=7680 or len(out)>=128:raise ValueError('Vocal segment limit')
        out.append(dict(Length=length,Pitch=pitch,Lyric=lyric,Intensity=intensity))
    for note in sorted(legacy['notes'],key=lambda n:(n['start'],n['id'])):
        a,b=tick(note['start']),tick(note['start']+note['duration']);lyric=lyrics[note['id']]
        if note['start']<source_end or a<end or b-a<10 or not 24<=note['pitch']<=96:raise ValueError('Monophonic vocal note range')
        if not isinstance(lyric,str) or not lyric or lyric!=lyric.strip() or lyric.upper()=='R' or len(lyric.encode('utf-16-le'))>64 or any(unicodedata.category(c) in ('Cc','Cs') for c in lyric):raise ValueError('Vocal lyric range')
        while end<a:
            gap=min(7680,a-end);add(gap,60,'R',0);end+=gap
        add(b-a,note['pitch'],lyric,max(1,min(100,round(Fraction(note['velocity']*100,127)))));end=b;source_end=note['start']+note['duration']
    m=load('teto_score311',ROOT/'Flutter/assets/embedded_python/mobile_teto281.py');m.draft_from_plan(out)
    return out

def main():
    p=argparse.ArgumentParser();sub=p.add_subparsers(dest='action',required=True)
    for op in ('prepare','verify'):
        q=sub.add_parser(op);q.add_argument('target',choices=('android','ios'));q.add_argument('destination',type=pathlib.Path)
    q=sub.add_parser('stage-bank');q.add_argument('archive',type=pathlib.Path);q.add_argument('receipt',type=pathlib.Path);q.add_argument('root',type=pathlib.Path)
    q=sub.add_parser('prepare-plan');q.add_argument('score',type=pathlib.Path);q.add_argument('track',type=int);q.add_argument('channel',type=int);q.add_argument('output',type=pathlib.Path)
    a=p.parse_args()
    if a.action=='prepare-plan':
        if a.score.stat().st_size>4*1024*1024:raise ValueError('Score file limit')
        rows=plan_from_midi(json.loads(a.score.read_text(encoding='utf8')),a.track,a.channel)
        with a.output.open('x',encoding='utf8') as f:json.dump(rows,f,ensure_ascii=False,allow_nan=False)
    elif a.action=='stage-bank':print(stage_bank(a.archive,a.receipt,a.root))
    else:print(json.dumps((prepare if a.action=='prepare' else lambda t,d:verify(d,t))(a.target,a.destination),indent=2))
if __name__=='__main__':main()
