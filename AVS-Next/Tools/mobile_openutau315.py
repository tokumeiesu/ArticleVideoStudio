"""Normal-build OpenUtau candidate routing. No SDK installation, runtime certification,
or fallback after a real build attempt. WSL uses its own Linux NDK, not Windows tools.
"""
import argparse, json, os, pathlib, platform, re, shutil, subprocess, sys, tempfile
import mobile_openutau311 as prior
import openutau_cache316 as cache316
ROOT=prior.ROOT
MARK='AVS_OPENUTAU315_PROBE='

def policy(target):
    v=os.environ.get('AVS_NEXT_OPENUTAU_'+target.upper(),'auto')
    if v not in ('auto','0','1'):raise ValueError('OpenUtau build policy must be auto, 0 or 1')
    return v

def capture(args,timeout=60):
    return subprocess.check_output(list(map(str,args)),text=True,encoding='utf-8',errors='strict',timeout=timeout).strip()

def probe(target):
    """Read-only host preflight; an available compiler is not a successful build."""
    missing=[]
    if target=='android':
        if sys.platform!='linux' or platform.machine().lower() not in ('x86_64','amd64'):return ['Linux x64 Bionic build host required']
        try:
            sdk,ndk,jdk,readelf=prior.android_tools()
            if readelf.parent.parent.name!='linux-x86_64':missing.append('Linux x64 NDK tools required')
            for n in ('clang','llvm-strip'):
                if not (readelf.parent/n).is_file():missing.append('NDK '+n)
            if not any((p/'bin/cmake').is_file() and (p/'bin/ninja').is_file() for p in (sdk/'cmake').glob('*')):
                for n in ('cmake','ninja'):
                    if not shutil.which(n):missing.append(n)
        except (RuntimeError,OSError,ValueError) as e:missing.append(str(e))
        for n in ('perl','make'):
            if not shutil.which(n):missing.append('OpenSSL '+n)
    elif target=='ios':
        if sys.platform!='darwin':return ['macOS/Xcode required']
        for n in ('cmake','xcrun'):
            if not shutil.which(n):missing.append(n)
        if shutil.which('xcrun'):
            try:
                sdk=capture(['xcrun','--sdk','iphoneos','--show-sdk-path'])
                if not pathlib.Path(sdk).is_dir():missing.append('iPhoneOS SDK')
            except (OSError,subprocess.SubprocessError,UnicodeError):missing.append('iPhoneOS SDK')
    else:raise ValueError('mobile target required')
    if not shutil.which('git'):missing.append('git')
    dotnet=shutil.which('dotnet')
    try:
        if not dotnet or not re.fullmatch(r'10\.0\.\d+(?:[-+][a-zA-Z0-9.-]+)?',capture([dotnet,'--version'])):missing.append('.NET 10 SDK')
    except (OSError,subprocess.SubprocessError,UnicodeError):missing.append('.NET 10 SDK/workload probe failed')
    return missing

def wsl_prefix():
    # Same argv-based WSL invocation as Foundation Universal Manager. Manager
    # 3.57 does not pass its GUI distro into the adapter; use WSL default unless
    # the explicit override is supplied. No shell interpolation of paths.
    exe=shutil.which('wsl.exe')
    if not exe:raise RuntimeError('WSL executable missing')
    distro=os.environ.get('AVS_NEXT_OPENUTAU_WSL_DISTRO','')
    if distro and (not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_. -]{0,127}',distro) or distro!=distro.strip()):raise ValueError('Invalid WSL distribution')
    return [exe,*(['-d',distro] if distro else []),'--exec']

def wpath(prefix,p):
    result=capture([*prefix,'wslpath','-a',p])
    if not result.startswith('/') or any(c in result for c in '\r\n\x00'):raise ValueError('Invalid WSL path conversion')
    return result

# Only constant shell source; paths and operation go through positional arguments.
SHELL='export PATH="$HOME/.dotnet:$HOME/.local/bin:$PATH"; exec python3 -B "$@"'

def wsl_command(prefix,script,action,*args):
    return [*prefix,'sh','-c',SHELL,'avs',script,action,*map(str,args)]

def wsl_probe(prefix,script):
    out=capture(wsl_command(prefix,script,'--probe','android'),timeout=120)
    matches=[line[len(MARK):] for line in out.splitlines() if line.startswith(MARK)]
    if len(matches)!=1:raise ValueError('Invalid WSL OpenUtau preflight response')
    r=json.loads(matches[0])
    if not isinstance(r,list) or any(not isinstance(x,str) or not x or len(x)>4096 for x in r):raise ValueError('Invalid WSL OpenUtau preflight result')
    return r

def discover_linux_sdk():
    """Reuse installed Linux SDKs on native Linux and WSL. No automatic install."""
    if not shutil.which('dotnet'):
        local=pathlib.Path.home()/'.dotnet'
        if (local/'dotnet').is_file() and os.access(local/'dotnet',os.X_OK):os.environ['PATH']=str(local)+os.pathsep+os.environ.get('PATH','')
    if not (os.environ.get('ANDROID_SDK_ROOT') or os.environ.get('ANDROID_HOME')):
        for p in (pathlib.Path.home()/'Android/Sdk',pathlib.Path.home()/'android-sdk',pathlib.Path('/opt/android-sdk')):
            if (p/'platforms').is_dir() and (p/'ndk/28.2.13676358/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-readelf').is_file():
                os.environ['ANDROID_SDK_ROOT']=str(p);break
    if not os.environ.get('JAVA_HOME'):
        java=shutil.which('java')
        if java:os.environ['JAVA_HOME']=str(pathlib.Path(java).resolve().parent.parent)

def transfer_linux_candidate(dest,cache=None):
    """Compile on Linux filesystem, then copy only verified artifacts to isolated
    Windows build work. No source modifications and no intermediate WSL ELF accepted.
    """
    import android_openutau313 as a
    discover_linux_sdk();missing=probe('android')
    if missing:raise RuntimeError('OpenUtau prerequisites: '+'; '.join(missing))
    dest=dest.absolute();prior.plain(dest.parent)
    if dest.exists() or dest.is_symlink():raise ValueError('OpenUtau output collision')
    tool=prior.android_tools()[3]
    with tempfile.TemporaryDirectory(prefix='avs-ou315-linux-') as td:
        work=pathlib.Path(td);candidate=work/'candidate'
        try:
            if cache is None:a.prepare(candidate);a.verify(candidate,tool)
            else:cache316.reuse('android',candidate,lambda p:cache316.build_with_archives(a.prepare,p,cache),lambda p:a.verify(p,tool),cache)
            with tempfile.TemporaryDirectory(prefix='avs-ou315-transfer-',dir=dest.parent) as staging:
                staged=pathlib.Path(staging)/'candidate';staged.mkdir()
                for n in (*a.LIBS,*a.NOTICES,a.RECEIPT):shutil.copy2(candidate/n,staged/n)
                a.verify(staged,tool)
                if dest.exists() or dest.is_symlink():raise ValueError('OpenUtau output collision')
                staged.rename(dest)
        finally:
            # Keep a bounded publish-log tail even when Linux staging is removed.
            # Diagnostics cannot replace or invalidate the primary build result.
            for source,name in (('openutau313-publish.log','openutau315-wsl-publish.log'),('openutau317-managed.log','openutau317-wsl-managed.log'),('openutau320-openssl.log','openutau320-wsl-openssl.log')):
                log=work/source;out=dest.parent/name
                if log.is_file():
                    try:
                        prior.plain(log)
                        with log.open('rb') as src,out.open('xb') as dst:
                            src.seek(max(0,log.stat().st_size-16*1024**2));shutil.copyfileobj(src,dst)
                    except (OSError,ValueError) as e:print('[OpenUtau315] compiler log copy failed:',e,flush=True)
    return a.verify(dest,tool)

def prepare(target,ctx):
    """Called from ordinary adapter prepare. Missing prerequisites in auto mode
    are recorded; required mode stops. Any actual build/verify failure stops.
    """
    p=policy(target);dest=ctx.work/('OpenUtau313' if target=='android' else 'OpenUtau312')
    report=ctx.work/'openutau315-build.json'
    def record(status,reason=None,route=None):
        row={'schema':1,'target':target,'policy':p,'status':status,'runtimeVerified':False,'route':route,'reason':reason}
        report.write_text(json.dumps(row,ensure_ascii=False,indent=2)+'\n',encoding='utf8');print('[OpenUtau315]',status,reason or route or '',flush=True)
    if p=='0':record('not-bundled','disabled');return None
    if dest.exists() or dest.is_symlink():raise ValueError('Unexpected preexisting OpenUtau build candidate')
    prefix=None;script=None;route='native-host'
    if target=='android' and sys.platform=='win32':
        route='WSL Linux x64'
        try:
            prefix=wsl_prefix();script=wpath(prefix,ROOT/'Tools/mobile_openutau315.py');missing=wsl_probe(prefix,script)
        except ValueError as e:
            record('failed',str(e),route);raise
        except (OSError,RuntimeError,subprocess.SubprocessError,UnicodeError) as e:missing=['WSL preflight unavailable: '+str(e)]
    else:
        if target=='android' and sys.platform=='linux':discover_linux_sdk()
        missing=probe(target)
    if missing:
        record('not-bundled','; '.join(missing),route)
        if p=='1':raise RuntimeError('Required OpenUtau prerequisites missing: '+'; '.join(missing))
        return None
    record('building',route=route)
    try:
        cache=cache316.home()
        if target=='android':
            import android_openutau313 as a
            tool=prior.android_tools()[3] # host Android NDK validates the final ELF again
            if prefix:
                destpath=wpath(prefix,dest.parent).rstrip('/')+'/'+dest.name
                opts=['--no-cache'] if os.environ.get('AVS_NEXT_OPENUTAU_CACHE')=='0' else []
                if cache is not None:
                    try:opts=['--cache-root',wpath(prefix,cache316.directory(cache))]
                    except (OSError,ValueError,RuntimeError,subprocess.SubprocessError,UnicodeError) as e:
                        cache316.log('WSL cache unavailable:',str(e));opts=['--no-cache']
                ctx.run(*wsl_command(prefix,script,'--transfer',destpath,*opts))
                a.verify(dest,tool)
            elif cache is None:a.prepare(dest);a.verify(dest,tool)
            else:cache316.reuse(target,dest,lambda p:cache316.build_with_archives(a.prepare,p,cache),lambda p:a.verify(p,tool),cache)
        else:
            import ios_openutau312 as i
            if cache is None:i.prepare(dest);i.verify(dest)
            else:cache316.reuse(target,dest,lambda p:cache316.build_with_archives(i.prepare,p,cache),i.verify,cache)
    except Exception as e:
        record('failed',str(e),route);raise
    record('candidate-verified-not-runtime-tested',route=route)
    return dest

def main():
    p=argparse.ArgumentParser();g=p.add_mutually_exclusive_group(required=True);g.add_argument('--probe',choices=['android','ios']);g.add_argument('--transfer',type=pathlib.Path);c=p.add_mutually_exclusive_group();c.add_argument('--cache-root',type=pathlib.Path);c.add_argument('--no-cache',action='store_true');a=p.parse_args()
    if a.probe:
        if a.probe=='android' and sys.platform=='linux':discover_linux_sdk()
        print(MARK+json.dumps(probe(a.probe),ensure_ascii=False));return 0
    if a.no_cache:cache=None
    elif a.cache_root:
        if not a.cache_root.is_absolute() or '..' in a.cache_root.parts or a.cache_root==ROOT or ROOT in a.cache_root.parents:raise ValueError('Invalid WSL OpenUtau cache root')
        cache=a.cache_root
    else:cache=cache316.home()
    transfer_linux_candidate(a.transfer,cache);return 0
if __name__=='__main__':sys.exit(main())
