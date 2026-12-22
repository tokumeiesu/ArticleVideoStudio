"""Opt-in Android ARM64 Bionic NativeAOT candidate (not runtime certified).
Reuse the pinned Foundation Core and legacy WORLDLINE build, without Mono/Java
interop. Use .NET 10's experimental linux-bionic-arm64 shared-library route.
No download of executable code on the device. Classic WORLDLINE only.
"""
import argparse, hashlib, json, os, pathlib, platform, re, shutil, subprocess, sys, tempfile
import mobile_openutau311 as prior
ROOT=prior.ROOT
HOST='libavs_openutau.so'; WORLD='libavs_mobwl.so'; CRYPTO='libcrypto.so'; SSL='libssl.so'; LIBS=(HOST,WORLD,CRYPTO,SSL)
RECEIPT='avs-openutau313.json'; NOTICES=('LICENSE-OPENUTAU.txt','NOTICE-WORLDLINE.txt','LICENSE-OPENSSL.txt')
ABI={'avs_openutau311_abi','avs_openutau311_call','avs_openutau311_cancel'}
WORLD_ABI={'F0','DecodeMgc','DecodeBap','WorldSynthesis','Resample','PhraseSynthNew','PhraseSynthDelete','PhraseSynthAddRequest','PhraseSynthSetCurves','PhraseSynthSynth','AvsMobFreeDouble','AvsMobFreeFloat','AvsMobBapSize'}
SYSTEM={'libc.so','libm.so','libdl.so','liblog.so','libandroid.so','libz.so'}

import openutau_aot317 as aot317
ssl_builder=prior.load('openssl320',prior.ANDROID/'Build-OpenSsl320.py')

neutral_project=aot317.neutral_project

def project(tree,worldline):return aot317.source_project(tree,worldline,'android')

def inspect(tool,path,name):
    """ELF headers and actual dynamic symbols; no execution of ARM64 on host."""
    prior.plain(path)
    if not path.is_file() or not 64<=path.stat().st_size<=512*1024**2:raise ValueError('OpenUtau native size')
    elf=prior.load('ou313_elf',ROOT/'Adapters/Android/diffusion_build289.py');elf.validate_elf(path.read_bytes())
    out=subprocess.check_output([str(tool),'-d','--dyn-syms','-l','-V','-W',str(path)],text=True,errors='replace',timeout=120)
    if re.findall(r'\(SONAME\).*?\[(.*?)\]',out)!=[name]:raise ValueError('OpenUtau SONAME mismatch '+name)
    if re.search(r'\((RPATH|RUNPATH|TEXTREL)\)|\bGLIBC_\d',out):raise ValueError('Unsupported native loader contract '+name)
    needed=set(re.findall(r'\(NEEDED\).*?\[(.*?)\]',out));required_deps={WORLD} if name==HOST else {CRYPTO} if name==SSL else set()
    allowed=SYSTEM|required_deps
    if name==HOST:allowed|={CRYPTO,SSL}
    if needed-allowed or required_deps-needed:raise ValueError('OpenUtau native dependencies '+str(sorted(needed)))
    exports={c[7].split('@')[0] for line in out.splitlines() if len(c:=line.split())>=8 and c[0].endswith(':') and c[4] in ('GLOBAL','WEAK') and c[5] in ('DEFAULT','PROTECTED') and c[6]!='UND'}
    required={HOST:ABI,WORLD:WORLD_ABI,CRYPTO:{'OpenSSL_version_num','EVP_sha256','EVP_DigestInit_ex'},SSL:{'SSL_CTX_new','TLS_method'}}[name]
    if required-exports or (name==WORLD and {'F0FrameCount','WorldSynthesisSampleCount'}&exports):raise ValueError('OpenUtau native exports '+str(sorted(required-exports)))
    return prior.sha(path)

def record(stage,tool):
    files={n:inspect(tool,stage/n,n) for n in LIBS}
    for n in NOTICES:
        p=stage/n;prior.plain(p)
        if not p.is_file() or not 0<p.stat().st_size<=16*1024**2:raise ValueError('Missing OpenUtau notice '+n)
        files[n]=prior.sha(p)
    return dict(schema=1,status='ANDROID_BIONIC_AOT_CANDIDATE_NOT_RUNTIME_TESTED',runtimeVerified=False,coreCommit=prior.CORE,worldlineCommit=prior.WORLD,abi=311,opensslVersion=ssl_builder.VERSION,opensslSourceSha256=ssl_builder.SHA,files=files)

def verify(stage,tool):
    p=stage/RECEIPT;prior.plain(p)
    if not p.is_file() or not 0<p.stat().st_size<8192:raise ValueError('OpenUtau candidate receipt size')
    r=json.loads(p.read_text(encoding='utf8'))
    if r!=record(stage,tool):raise ValueError('OpenUtau candidate receipt mismatch')
    return r

def prepare(dest,archive_cache=None):
    if sys.platform!='linux' or platform.machine() not in ('x86_64','amd64'):raise RuntimeError('Experimental OpenUtau Bionic route requires Linux x64 build host (WSL may be used as a Linux host)')
    sdk,ndk,jdk,tool=prior.android_tools();dotnet=shutil.which('dotnet')
    if not dotnet:raise RuntimeError('.NET 10 SDK missing')
    version=subprocess.check_output([dotnet,'--version'],text=True,timeout=60).strip()
    if not re.fullmatch(r'10\.0\.\d+(?:[-+][a-zA-Z0-9.-]+)?',version):raise RuntimeError('.NET 10 SDK required: '+version)
    if not (tool.parent/'clang').is_file():raise RuntimeError('NDK clang missing')
    dest=dest.absolute();dest.parent.mkdir(parents=True,exist_ok=True);prior.plain(dest.parent)
    if dest.exists() or dest.is_symlink():return verify(dest,tool)
    with tempfile.TemporaryDirectory(prefix='avs-ou313-',dir=dest.parent) as td:
        work=pathlib.Path(td);tree=work/'source';stage=work/'candidate';stage.mkdir();host=work/'host';host.mkdir()
        aot317.prepare_managed_source(tree,'android')
        native=tree/'avs-native/arm64-v8a'/WORLD
        csproj=aot317.write_host_project(tree,host,native,'android')
        output=work/'publish';log=dest.parent/'openutau313-publish.log'
        env=dict(os.environ,PATH=str(tool.parent)+os.pathsep+os.environ.get('PATH',''),ANDROID_NDK_HOME=str(ndk),ANDROID_NDK_ROOT=str(ndk))
        aot317.compile_entry(dotnet,csproj,dest.parent/'openutau317-managed.log',env,probe=True)
        # The original Foundation native builder now runs only after the actual
        # entry/Core/Builtin C# compilation has succeeded.
        builder=prior.load('worldline318',prior.ANDROID/'Build-MobileWorldline-Fix12.py')
        old=os.environ.get('ANDROID_NDK_HOME');os.environ['ANDROID_NDK_HOME']=str(ndk)
        try:r=builder.build(sdk,work/'Worldline-E10d2e',native,tool,archive_cache=archive_cache)
        finally:
            if old is None:os.environ.pop('ANDROID_NDK_HOME',None)
            else:os.environ['ANDROID_NDK_HOME']=old
        if r['legacy_source_commit']!=prior.WORLD or r['packaged_sha256']!=inspect(tool,native,WORLD):raise ValueError('Foundation native receipt mismatch')
        # .NET Bionic uses app-provided OpenSSL, not the Android system BoringSSL.
        ssl_builder.build(ndk,tool,work/'openssl',stage,builder.common.download,archive_cache)
        for name in (CRYPTO,SSL):inspect(tool,stage/name,name)
        # Make the validated libraries available to the linker as well as the
        # runtime's dynamic lookup. This does not force any new global P/Invoke.
        env['LIBRARY_PATH']=str(stage)
        # Documented experimental Bionic route. Do not suppress AOT/link warnings.
        try:
            with log.open('wb') as f:subprocess.run([dotnet,'publish',str(csproj),'-c','Release','-r','linux-bionic-arm64','-p:DisableUnsupportedError=true','-p:PublishAotUsingRuntimePack=true','-o',str(output)],cwd=host,env=env,stdout=f,stderr=subprocess.STDOUT,check=True,timeout=3600)
        except (subprocess.CalledProcessError,subprocess.TimeoutExpired) as e:
            with log.open('rb') as f:f.seek(max(0,log.stat().st_size-16384));tail=f.read().decode('utf8',errors='replace')
            raise RuntimeError('Bionic NativeAOT publish failed:\n'+tail) from e
        images=[p for p in (output/'avs_openutau.so',output/HOST) if p.is_file()]
        if len(images)!=1:raise ValueError('Expected exactly one NativeAOT shared library')
        shutil.copy2(images[0],stage/HOST);shutil.copy2(native,stage/WORLD)
        shutil.copy2(tree/'LICENSE.txt',stage/NOTICES[0]);shutil.copy2(tree/'avs-native/NOTICE-MobileWorldline.txt',stage/NOTICES[1])
        (stage/RECEIPT).write_text(json.dumps(record(stage,tool),indent=2)+'\n',encoding='utf8');verify(stage,tool)
        if dest.exists() or dest.is_symlink():raise ValueError('OpenUtau destination collision')
        stage.rename(dest)
    return verify(dest,tool)

def attach(stage,app,tool):
    verify(stage,tool);base=app/'android/app';jni=base/'src/main/jniLibs/arm64-v8a';assets=base/'src/main/assets'
    files=[p for p in (base/'build.gradle.kts',base/'build.gradle') if p.is_file()]
    if len(files)!=1:raise ValueError('Expected one app Gradle script')
    gradle=files[0];original=gradle.read_bytes();text=original.decode('utf8')
    pairs=[(stage/n,jni/n) for n in LIBS]+[(stage/n,assets/('openutau313-'+n)) for n in NOTICES]+[(stage/RECEIPT,assets/RECEIPT)]
    if any(d.exists() or d.is_symlink() for _,d in pairs) or 'AVS_OPENUTAU313_KEEP' in text:raise ValueError('OpenUtau packaging collision')
    copied=[]
    try:
        for src,dst in pairs:
            dst.parent.mkdir(parents=True,exist_ok=True);copied.append(dst);shutil.copy2(src,dst)
        clauses='\n'.join('android { packaging { jniLibs { keepDebugSymbols += '+('"**/'+n+'"' if gradle.suffix=='.kts' else '["**/'+n+'"]')+' } } }' for n in LIBS)
        gradle.write_text(text+'\n// AVS_OPENUTAU313_KEEP\n'+clauses+'\n',encoding='utf8')
        for src,dst in pairs:
            if prior.sha(src)!=prior.sha(dst):raise ValueError('OpenUtau staged copy mismatch')
    except BaseException:
        for p in copied:p.unlink(missing_ok=True)
        gradle.write_bytes(original);raise

def verify_apk(z,stage,tool):
    expected=verify(stage,tool);paths={n:'lib/arm64-v8a/'+n for n in LIBS}|{n:'assets/openutau313-'+n for n in NOTICES}
    for path in (*paths.values(),'assets/'+RECEIPT):
        if z.namelist().count(path)!=1:raise ValueError('Missing/duplicate APK OpenUtau file '+path)
    if z.read('assets/'+RECEIPT)!=(stage/RECEIPT).read_bytes():raise ValueError('APK OpenUtau receipt mismatch')
    for n,path in paths.items():
        if z.getinfo(path).file_size!=(stage/n).stat().st_size:raise ValueError('APK OpenUtau size mismatch '+n)
        with z.open(path) as f:h=hashlib.file_digest(f,'sha256').hexdigest()
        if h!=expected['files'][n]:raise ValueError('APK OpenUtau hash mismatch '+n)
    if any(n.startswith('lib/') and n.split('/')[-1] in LIBS and n not in paths.values() for n in z.namelist()):raise ValueError('Unexpected OpenUtau APK ABI')
    return expected

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('destination',type=pathlib.Path);a=p.parse_args();print(json.dumps(prepare(a.destination),indent=2))
