"""Local, unsigned OpenUtau candidate cache. Never runtime certification.
Reuse only a complete candidate from the same known build inputs; re-run native
inspection after copying to isolated build work. No source-tree writes or SDK install.
"""
import hashlib,json,os,pathlib,platform,re,shutil,subprocess,tempfile,uuid
import mobile_openutau311 as prior
ROOT=prior.ROOT
ENTRY=re.compile(r'entry-[0-9a-f]{32}')


def home(root=ROOT):
    mode=os.environ.get('AVS_NEXT_OPENUTAU_CACHE','auto')
    if mode not in ('auto','0'):raise ValueError('OpenUtau cache policy must be auto or 0')
    if mode=='0':return None
    override=os.environ.get('AVS_NEXT_OPENUTAU_CACHE_ROOT')
    if override:
        p=pathlib.Path(override)
        if not p.is_absolute() or '..' in p.parts or p==root or root in p.parents:raise ValueError('Cache must be absolute and outside canonical source')
        return p
    # Actual Manager 3.57 layout, not an inferred Documents/Downloads path.
    if (root.name=='Source' and root.parent.name in ('android','ios') and
        root.parents[1].name.startswith('Build-') and root.parents[2].name=='AVS-Next-Releases' and
        (root.parents[3]/'UniversalManager').is_dir()):
        return root.parents[3]/'UniversalManager/Toolchains/Next/OpenUtau316'
    return None


def digest(obj):
    return hashlib.sha256(json.dumps(obj,sort_keys=True,separators=(',',':'),ensure_ascii=False).encode('utf8')).hexdigest()


def source_files(root=ROOT):
    # Reuse Foundation's exact-file inventory contract. Conservative union for
    # both targets because the iOS and Android hosts share patches and exports.
    paths=[*root.glob('Adapters/Android/BuildSupport/**/*'),*root.glob('Adapters/iOS/BuildSupport/**/*')]
    paths += [root/x for x in ('Tools/mobile_openutau311.py','Tools/mobile_openutau315.py','Tools/android_openutau313.py','Tools/ios_openutau312.py','Tools/openutau_cache316.py','Tools/openutau_aot317.py','Adapters/Android/diffusion_build289.py')]
    files={}
    for p in sorted(set(paths)):
        if '__pycache__' in p.parts or p.suffix=='.pyc':continue
        prior.plain(p)
        if p.is_dir():continue
        if not p.is_file():raise ValueError('Nonregular OpenUtau build input')
        files[p.relative_to(root).as_posix()]=prior.sha(p)
    if not files:raise ValueError('Missing OpenUtau build inputs')
    return files


def capture(*args):
    return subprocess.check_output(list(map(str,args)),text=True,encoding='utf8',errors='strict',timeout=120).strip()


def executable(name):
    p=shutil.which(name)
    if not p:raise ValueError('Missing cache identity tool '+name)
    return pathlib.Path(p).resolve(strict=True)


def identity(target):
    # Identity of selected local build tools, not a complete reproducible NuGet
    # lock. The original build still uses its existing package restore policy.
    dotnet=executable('dotnet')
    v=capture(dotnet,'--version')
    tools={'dotnet':prior.sha(dotnet),'sdk':v,'sdks':capture(dotnet,'--list-sdks'),'info':capture(dotnet,'--info')}
    git=executable('git');tools['git']=[prior.sha(git),capture(git,'--version')]
    if target=='android':
        sdk,ndk,jdk,readelf=prior.android_tools()
        cmake=next((p for p in sorted((sdk/'cmake').glob('*/bin/cmake'),reverse=True) if p.is_file() and p.with_name('ninja').is_file()),None)
        ninja=cmake.with_name('ninja') if cmake else executable('ninja');cmake=cmake or executable('cmake')
        for name,p in {'ndk-properties':ndk/'source.properties','ndk-toolchain':ndk/'build/cmake/android.toolchain.cmake','clang':readelf.parent/'clang','ld.lld':readelf.parent/'ld.lld','readelf':readelf,'strip':readelf.parent/'llvm-strip','java':jdk/'bin/java','cmake':cmake,'ninja':ninja}.items():
            tools[name]=prior.sha(p.resolve(strict=True))
        for n in ('perl','make'):
            exe=executable(n);tools[n]=[prior.sha(exe),capture(exe,'--version')]
        tools['ndk-path']=str(ndk.resolve());tools['sdk-path']=str(sdk.resolve());tools['java-version']=capture(jdk/'bin/java','--version');tools['clang-version']=capture(readelf.parent/'clang','--version');tools['cmake-version']=capture(cmake,'--version');tools['ninja-version']=capture(ninja,'--version')
    elif target=='ios':
        xcrun=executable('xcrun');tools['xcrun']=prior.sha(xcrun);tools['xcode']=capture(executable('xcodebuild'),'-version');tools['workloads']=capture(dotnet,'workload','list');sdk=pathlib.Path(capture(xcrun,'--sdk','iphoneos','--show-sdk-path'));tools['sdk-path']=str(sdk)
        settings=next((sdk/n for n in ('SDKSettings.json','SDKSettings.plist') if (sdk/n).is_file()),None)
        if settings is None:raise ValueError('iOS SDK settings missing')
        tools['sdk-settings']=prior.sha(settings)
        for n in ('clang','ld','otool','nm','install_name_tool'):
            tools[n]=prior.sha(pathlib.Path(capture(xcrun,'--sdk','iphoneos','--find',n)).resolve(strict=True))
        cmake=executable('cmake');tools['cmake']=[prior.sha(cmake),capture(cmake,'--version')]
    else:raise ValueError('mobile target required')
    # Hash only, never write raw environment values or paths into cache receipt.
    env={k:os.environ.get(k,'') for k in ('CC','CXX','CFLAGS','CXXFLAGS','LDFLAGS','PATH','DOTNET_ROOT','MSBuildSDKsPath','NUGET_PACKAGES','DEVELOPER_DIR','SDKROOT','ANDROID_NDK_HOME','ANDROID_NDK_ROOT')}
    return {'schema':1,'target':target,'host':platform.system()+'-'+platform.machine(),'abi':311,'core':prior.CORE,'worldline':prior.WORLD,'source':digest(source_files()),'tools':digest(tools),'environment':digest(env)}


def expected(target):
    if target=='android':
        import android_openutau313 as a
        return set((*a.LIBS,*a.NOTICES,a.RECEIPT))
    if target=='ios':
        import ios_openutau312 as i
        return {*(f'Frameworks/{n}.framework/{f}' for n in i.NAMES for f in (n,'Info.plist')),*(f'{i.RES}/{n}' for n in ('receipt.json','LICENSE-OPENUTAU.txt','NOTICE-WORLDLINE.txt','publish.log'))}
    raise ValueError('mobile target required')


def inventory(p,target):
    prior.plain(p);wanted=expected(target);dirs={str(q) for n in wanted for q in pathlib.PurePosixPath(n).parents if str(q)!='.'};out={}
    for f in p.rglob('*'):
        prior.plain(f);rel=f.relative_to(p).as_posix()
        if f.is_dir():
            if rel not in dirs:raise ValueError('Unexpected cache directory '+rel)
            continue
        if not f.is_file() or rel not in wanted or not 0<f.stat().st_size<=512*1024**2:raise ValueError('Unexpected cache file '+rel)
        out[rel]=prior.sha(f)
    if set(out)!=wanted:raise ValueError('Incomplete cache candidate')
    return out


def directory(p):
    # Check all existing ancestors before creating children (including junctions).
    if p.exists() or p.is_symlink():
        prior.plain(p)
        if not p.is_dir():raise ValueError('Cache directory required')
    else:
        directory(p.parent);p.mkdir(exist_ok=True);prior.plain(p)
    return p


def check(entry,ident,verify):
    prior.plain(entry)
    if {x.name for x in entry.iterdir()}!={'receipt.json','candidate'}:raise ValueError('Unexpected cache entry')
    p=entry/'receipt.json';prior.plain(p)
    if not p.is_file() or not 0<p.stat().st_size<=32768:raise ValueError('Invalid cache receipt size')
    r=json.loads(p.read_text(encoding='utf8'));actual=inventory(entry/'candidate',ident['target'])
    if r!={'schema':1,'identity':ident,'runtimeVerified':False,'files':actual}:raise ValueError('OpenUtau cache receipt mismatch')
    verify(entry/'candidate');return actual


def copy_files(source,dest,target):
    dest.mkdir()
    for n in sorted(expected(target)):
        p=source/n;prior.plain(p);d=dest/n;d.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(p,d)


def log(*msg):print('[OpenUtau316 cache]',*msg,flush=True)


def build_with_archives(build,dest,cache):
    """Persistent fixed archives, but native build scratch remains on the host.
    If the archive cache itself is unavailable, retain the original build path.
    A real download/build failure still propagates.
    """
    try:archives=directory(cache/'archives')
    except (OSError,ValueError) as e:
        log('archive cache unavailable:',str(e));return build(dest)
    return build(dest,archive_cache=archives)


def reuse(target,dest,build,verify,cache):
    """Immutable generations tolerate killed/concurrent publishers. Bad entries
    are retained for diagnosis, not trusted or silently overwritten. Fresh build
    failure is never swallowed. No cache means the original build behavior.
    """
    if dest.exists() or dest.is_symlink():raise ValueError('OpenUtau cache destination collision')
    ident=None;bucket=None
    if cache is not None:
        try:
            ident=identity(target);bucket=directory(cache/target/digest(ident))
            for entry in sorted(bucket.iterdir(),reverse=True):
                if not ENTRY.fullmatch(entry.name):continue
                try:
                    hashes=check(entry,ident,verify)
                    with tempfile.TemporaryDirectory(prefix='avs-ou316-copy-',dir=dest.parent) as td:
                        staged=pathlib.Path(td)/'candidate';copy_files(entry/'candidate',staged,target)
                        if inventory(staged,target)!=hashes:raise ValueError('Cache changed during copy')
                        verify(staged)
                        if dest.exists() or dest.is_symlink():raise ValueError('OpenUtau cache destination collision')
                        staged.rename(dest)
                    log('hit',target,digest(ident));return verify(dest)
                except (OSError,ValueError,RuntimeError,subprocess.SubprocessError) as e:
                    if dest.exists() or dest.is_symlink():raise
                    log('rejected entry',entry.name,str(e))
            log('miss',target,digest(ident))
        except (OSError,ValueError,RuntimeError,subprocess.SubprocessError) as e:
            if dest.exists() or dest.is_symlink():raise
            log('unavailable; building fresh:',str(e));ident=None;bucket=None
    build(dest);result=verify(dest) # never cache or return a failed build
    if bucket is not None and ident is not None:
        try:
            # Tools/inputs changing during build must not populate the old key.
            if identity(target)!=ident:raise ValueError('Build identity changed')
            hashes=inventory(dest,target)
            with tempfile.TemporaryDirectory(prefix='avs-ou316-stage-',dir=bucket) as td:
                entry=pathlib.Path(td)/'entry';entry.mkdir();copy_files(dest,entry/'candidate',target)
                if inventory(entry/'candidate',target)!=hashes:raise ValueError('Cache publication copy mismatch')
                (entry/'receipt.json').write_text(json.dumps({'schema':1,'identity':ident,'runtimeVerified':False,'files':hashes},indent=2)+'\n',encoding='utf8')
                check(entry,ident,verify);entry.rename(bucket/('entry-'+uuid.uuid4().hex))
            log('published',target,digest(ident))
        except (OSError,ValueError,RuntimeError,subprocess.SubprocessError) as e:log('publication skipped:',str(e))
    return result
