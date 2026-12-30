"""Optional APK-bundled Vulkan profile; reuse the verified CPU source and licenses.
Port of Foundation Get-AVS-GenerationPlatform / Build-AVS-AndroidGeneration-E11.
Auto skips only missing prerequisites; a configured/started Vulkan build must pass.
"""
from build_speed import cmake_jobs
import contextlib, json, os, re, runpy, shutil, subprocess, string, sys
from pathlib import Path
CPU=runpy.run_path(str(Path(__file__).with_name('diffusion_build289.py')))
LIB='libavs_diffusion_vulkan291.so'
RECEIPT='avs-diffusion291-vulkan.json'
API=29
MODE='AVS_GENERATION_BACKEND'

def mode():
    value=os.environ.get(MODE,'auto').lower()
    if value not in ('auto','cpu','vulkan'):raise RuntimeError('AVS_GENERATION_BACKEND must be auto, cpu or vulkan')
    return value

def loader_tools(ndk):
    suffix='.exe' if os.name=='nt' else ''
    llvm=ndk/'toolchains/llvm/prebuilt'
    hosts=[p for p in sorted(llvm.glob('*')) if (p/'bin'/('llvm-nm'+suffix)).is_file()]
    if len(hosts)!=1:return None
    host=hosts[0];loader=host/f'sysroot/usr/lib/aarch64-linux-android/{API}/libvulkan.so'
    if not loader.is_file():return None
    return host,loader,host/'bin'/('llvm-nm'+suffix)

def mac_brew():
    # Reuse an existing Homebrew installation only. No bootstrap or sudo.
    candidate=shutil.which('brew')
    if candidate:return candidate
    return next((str(p) for p in (Path('/opt/homebrew/bin/brew'),Path('/usr/local/bin/brew')) if p.is_file()),None)

def mac_sdk_roots():
    brew=mac_brew()
    if not brew:return []
    try:raw=subprocess.check_output([brew,'--prefix'],text=True,timeout=15).strip()
    except (OSError,subprocess.SubprocessError):return []
    prefix=Path(raw)
    if not raw or not prefix.is_absolute() or not prefix.is_dir():return []
    return [prefix/'opt'/p for p in ('vulkan-headers','shaderc','spirv-headers')]+[prefix]

def discover(ndk):
    base=loader_tools(ndk)
    if base is None:return None
    host,loader,nm=base
    suffix='.exe' if os.name=='nt' else ''
    roots=[]
    if os.environ.get('VULKAN_SDK'):roots.append(Path(os.environ['VULKAN_SDK']))
    if os.name=='nt' and os.environ.get('SystemDrive'):
        roots.extend(sorted((Path(os.environ['SystemDrive']+'/')/'VulkanSDK').glob('*'),reverse=True))
    if sys.platform=='darwin':roots.extend(mac_sdk_roots())
    roots.extend([host/'sysroot/usr',Path('/usr')])
    # Prefer the installed Vulkan SDK on Windows (includes Vulkan-Hpp and SPIR-V-Headers).
    headers=next((p for root in roots for p in (root/'Include',root/'include') if (p/'vulkan/vulkan.hpp').is_file() and (p/'vulkan/vulkan.h').is_file()),None)
    shaders=[p for root in roots for p in (root/'Bin'/('glslc'+suffix),root/'bin'/('glslc'+suffix))]
    shaders += list((ndk/'shader-tools').glob('*/glslc'+suffix))
    found=shutil.which('glslc')
    if found:shaders.append(Path(found))
    shader=next((p for p in shaders if p.is_file()),None)
    if headers is None or shader is None:return None
    spirv=next((p for root in roots if root.is_dir() for p in (root/'share/spirv-headers/cmake',root/'share/cmake/SPIRV-Headers',root/'lib/cmake/SPIRV-Headers',root/'Lib/cmake/SPIRV-Headers',root/'share/cmake/spirv-headers') if (p/'SPIRV-HeadersConfig.cmake').is_file()),None)
    return dict(loader=loader.resolve(),nm=nm.resolve(),headers=headers.resolve(),shader=shader.resolve(),spirv=spirv.resolve() if spirv else None)

# Reuse the existing desktop adapter package identities and Manager's exact
# WinGet / OS package-manager policy. Only host tools, never a GPU driver.
def install_plan():
    if os.name=='nt':
        winget=shutil.which('winget.exe') or shutil.which('winget')
        if winget:return [winget,'install','--id','KhronosGroup.VulkanSDK','--exact','--source','winget','--architecture','x64','--interactive']
    elif sys.platform=='darwin':
        brew=mac_brew()
        if brew:return [brew,'install','vulkan-headers','shaderc','spirv-headers']
    elif sys.platform.startswith('linux'):
        for args in (['/usr/bin/apt-get','install','-y','libvulkan-dev','glslc','spirv-headers'],['/usr/bin/dnf','install','-y','vulkan-loader-devel','vulkan-headers','shaderc','spirv-headers'],['/usr/bin/pacman','-S','--needed','--noconfirm','vulkan-headers','vulkan-icd-loader','shaderc','spirv-headers']):
            if not Path(args[0]).is_file():continue
            if os.geteuid()==0:return args
            if Path('/usr/bin/pkexec').is_file():return ['/usr/bin/pkexec',*args]
    return None

def approve_install(args):
    policy=os.environ.get('AVS_ANDROID_VULKAN_SETUP','ask').lower()
    if policy not in ('ask','never','approved'):raise RuntimeError('AVS_ANDROID_VULKAN_SETUP must be ask, never or approved')
    if policy=='never':return False
    if policy=='approved':return True
    message='Android Vulkan build requires host SDK tools. Install the following OS packages? No GPU driver changes.\n\n'+subprocess.list2cmdline(args)
    if os.name=='nt':
        # Manager 3.57 calls the Next builder inside its GUI process. A native
        # consent dialog works even without console stdin; default is No.
        import ctypes
        return ctypes.windll.user32.MessageBoxW(None,message,'AVS Android Vulkan SDK',0x00000004|0x00000020|0x00000100|0x00040000)==6
    if sys.stdin is not None and sys.stdin.isatty():
        try:return input(message+' [y/N]: ').strip().lower() in ('y','yes')
        except EOFError:return False
    if sys.platform=='darwin':
        # Pass the text as argv, not as interpolated AppleScript source.
        script='on run argv\n display dialog (item 1 of argv) with title "AVS Android Vulkan SDK" buttons {"Cancel", "Install"} default button "Cancel" cancel button "Cancel"\nend run'
        try:return subprocess.run(['/usr/bin/osascript','-e',script,message],check=False).returncode==0
        except OSError:return False
    zenity=shutil.which('zenity')
    if zenity and (os.environ.get('DISPLAY') or os.environ.get('WAYLAND_DISPLAY')):
        return subprocess.run([zenity,'--question','--title=AVS Android Vulkan SDK','--text='+message],check=False).returncode==0
    return False

def ensure_tools(ctx,ndk,profile):
    if profile=='cpu':return None
    tools=discover(ndk)
    if tools is not None:return tools
    # A desktop SDK cannot repair a missing Android NDK loader. Never launch
    # a system installer for that condition or for an explicitly CPU build.
    if loader_tools(ndk) is None:return None
    args=install_plan()
    if args is None or not approve_install(args):return None
    print('[INFO] Android Vulkan host SDK installation approved',flush=True)
    ctx.run(*args,cwd=ctx.work)
    tools=discover(ndk)
    if tools is None:raise RuntimeError('Approved Android Vulkan SDK installation completed but required headers/glslc remain unavailable')
    return tools

def shader_probe(ctx,work,tools):
    symbols=subprocess.check_output([str(tools['nm']),'-D','--defined-only',str(tools['loader'])],text=True,errors='replace')
    if not re.search(r'(?m)\bvkGetPhysicalDeviceFeatures2(?:@[^\s]+)?\s*$',symbols):raise RuntimeError('Android Vulkan loader lacks Vulkan 1.1 entry point')
    src=work/'probe.comp';out=work/'probe.spv'
    src.write_text('#version 450\nlayout(local_size_x=1) in;\nvoid main() {}\n',encoding='ascii')
    ctx.run(tools['shader'],'--version',cwd=work)
    ctx.run(tools['shader'],'--target-env=vulkan1.1','-fshader-stage=compute',src,'-o',out,cwd=work)
    data=out.read_bytes()
    if len(data)<20 or len(data)%4 or data[:4]!=b'\x03\x02\x23\x07':raise RuntimeError('Host glslc did not produce SPIR-V')

@contextlib.contextmanager
def host_environment():
    """Port the old host compiler initialization, scoped to this build only."""
    previous=dict(os.environ)
    try:
        if os.name=='nt':
            if not (shutil.which('cl.exe') and shutil.which('link.exe') and os.environ.get('INCLUDE') and os.environ.get('LIB') and os.environ.get('VSCMD_ARG_TGT_ARCH','').lower() in ('x64','amd64')):
                vswhere=Path(os.environ.get('ProgramFiles(x86)','C:/Program Files (x86)'))/'Microsoft Visual Studio/Installer/vswhere.exe'
                if not vswhere.is_file():raise RuntimeError('Vulkan host MSVC missing; install Visual Studio C++ tools')
                install=subprocess.check_output([str(vswhere),'-latest','-products','*','-requires','Microsoft.VisualStudio.Component.VC.Tools.x86.x64','-property','installationPath'],text=True).strip()
                vcvars=Path(install)/'VC/Auxiliary/Build/vcvars64.bat'
                if not install or not vcvars.is_file():raise RuntimeError('Vulkan host vcvars64 missing')
                # Never export credentials from cmd; retain only native compiler variables.
                env={k:v for k,v in os.environ.items() if re.fullmatch(r'(?i)(PATH|SystemRoot|SystemDrive|ComSpec|TEMP|TMP|ProgramFiles.*|ProgramData|USERPROFILE|LOCALAPPDATA|APPDATA|PROCESSOR_ARCHITECTURE|NUMBER_OF_PROCESSORS|PATHEXT|windir)',k)}
                env['AVS_VCVARS64']=str(vcvars)
                raw=subprocess.check_output([os.environ.get('ComSpec','cmd.exe'),'/d','/u','/c','call "%AVS_VCVARS64%" >nul && set'],env=env,timeout=120).decode('utf-16le')
                for line in raw.splitlines():
                    k,sep,v=line.partition('=')
                    if sep and re.fullmatch(r'(?i)(PATH|INCLUDE|LIB|LIBPATH|VSCMD_.*|__VSCMD_.*|VC.*|VS.*|WindowsSDK.*|WindowsLibPath|UniversalCRTSDKDir|UCRTVersion|ExtensionSdkDir|NETFXSDKDir|FrameworkDir.*|FrameworkVersion.*|DevEnvDir|CommandPromptType)',k):os.environ[k]=v
            for key in ('Platform','PlatformTarget','RuntimeIdentifier','RuntimeIdentifiers'):os.environ.pop(key,None)
            if not (shutil.which('cl.exe') and shutil.which('link.exe') and os.environ.get('INCLUDE') and os.environ.get('LIB') and os.environ.get('VSCMD_ARG_TGT_ARCH','').lower() in ('x64','amd64')):raise RuntimeError('Vulkan host MSVC initialization failed')
        yield
    finally:
        os.environ.clear();os.environ.update(previous)

@contextlib.contextmanager
def short_root(root):
    # Same temporary SUBST strategy as Foundation; do not alter durable paths.
    if os.name!='nt':yield root;return
    subst=Path(os.environ['SystemRoot'])/'System32/subst.exe'
    drive=None
    try:
        for letter in reversed(string.ascii_uppercase[4:]):
            candidate=letter+':'
            if Path(candidate+'/').exists():continue
            if subprocess.run([str(subst),candidate,str(root.resolve())],capture_output=True).returncode==0:
                drive=candidate;break
        if drive is None:raise RuntimeError('No free temporary drive for Vulkan build')
        yield Path(drive+'/')
    finally:
        if drive is not None:subprocess.run([str(subst),drive,'/D'],check=True)

def cmake_tools(sdk):
    suffix='.exe' if os.name=='nt' else ''
    c=next((p for p in sorted((sdk/'cmake').glob('*/bin/cmake'+suffix),reverse=True) if p.is_file() and p.with_name('ninja'+suffix).is_file()),None)
    if c:return c,c.with_name('ninja'+suffix)
    c,n=shutil.which('cmake'),shutil.which('ninja')
    if not c or not n:raise RuntimeError('Vulkan CMake/Ninja missing')
    return Path(c),Path(n)

def configure(cmake,ninja,tc,src,bridge,work,tools):
    return [cmake,'-S',work,'-B',work/'out','-G','Ninja','-DCMAKE_MAKE_PROGRAM='+ninja.as_posix(),'-DCMAKE_TOOLCHAIN_FILE='+tc.as_posix(),'-DANDROID_ABI=arm64-v8a','-DANDROID_PLATFORM=android-29','-DANDROID_STL=c++_static','-DCMAKE_BUILD_TYPE=Release','-DAVS_SD_SOURCE='+src.as_posix(),'-DAVS_BRIDGE='+bridge.as_posix(),'-DVulkan_GLSLC_EXECUTABLE='+tools['shader'].as_posix(),'-DVulkan_LIBRARY='+tools['loader'].as_posix(),'-DVulkan_INCLUDE_DIR='+tools['headers'].as_posix()]+(['-DSPIRV-Headers_DIR='+tools['spirv'].as_posix()] if tools['spirv'] else [])

def preserve(app):
    base=app/'android/app';files=[p for p in (base/'build.gradle.kts',base/'build.gradle') if p.is_file()]
    if len(files)!=1:raise RuntimeError('Expected one Android app Gradle file')
    p=files[0];marker='// AVS diffusion291 Vulkan provenance';text=p.read_text(encoding='utf8')
    if marker in text:return
    block='android { packaging { jniLibs { keepDebugSymbols += "**/'+LIB+'" } } }' if p.suffix=='.kts' else 'android { packaging { jniLibs { keepDebugSymbols += ["**/'+LIB+'"] } } }'
    p.write_text(text+'\n'+marker+'\n'+block+'\n',encoding='utf8')

def record(data,licenses):
    return {'commit':CPU['COMMIT'],'backend':'vulkan','status':'bundled','androidApi':API,'abi':11003,'graphAbi':1,'jobAbi':290,'sha256':CPU['sha'](data),'licensesSha256':CPU['sha'](licenses)}

def prepare(ctx):
    profile=mode();assets=ctx.app/'android/app/src/main/assets';dst=ctx.app/'android/app/src/main/jniLibs/arm64-v8a';receipt=assets/RECEIPT
    if receipt.exists() or (dst/LIB).exists():raise RuntimeError('Stale Vulkan build staging')
    ndk=Path(os.environ.get('ANDROID_NDK_HOME') or os.environ.get('ANDROID_NDK_ROOT') or '')
    tools=ensure_tools(ctx,ndk,profile)
    if tools is None:
        if profile=='vulkan':raise RuntimeError('Android Vulkan prerequisites missing: API 29 loader, Vulkan-Hpp and host glslc')
        reason='explicit-cpu' if profile=='cpu' else 'missing-prerequisites'
        receipt.write_text(json.dumps({'status':'not-bundled','reason':reason}),encoding='utf8');print('[INFO] Android diffusion Vulkan not bundled: '+reason+'; CPU retained',flush=True);return
    sdk=Path(os.environ.get('ANDROID_SDK_ROOT') or os.environ.get('ANDROID_HOME') or '')
    cmake,ninja=cmake_tools(sdk);tc=ndk/'build/cmake/android.toolchain.cmake'
    src=ctx.work/'diffusion289/source'
    if not (src/'include/stable-diffusion.h').is_file():raise RuntimeError('Verified CPU source missing')
    work=ctx.work/'diffusion291';work.mkdir();bridge=work/'bridge';shutil.copytree(ctx.source/'Flutter/assets/environment/diffusion',bridge)
    shutil.copy2(ctx.source/'Adapters/Android/Diffusion291.cmake.txt',work/'CMakeLists.txt');shutil.copy2(ctx.source/'Core/native_diffusion/AvsDiffusionJob290.cpp',work/'AvsDiffusionJob290.cpp')
    with host_environment(),short_root(ctx.work) as short:
        w=short/'diffusion291';s=short/'diffusion289/source';b=w/'bridge';shader_probe(ctx,w,tools)
        os.environ['PATH']=os.pathsep.join([str(ninja.parent),str(tools['shader'].parent),os.environ.get('PATH','')])
        if os.name=='nt':
            host=w/'host.cpp';exe=w/'host.exe';host.write_text('#include <vector>\nint main(){std::vector<int> v{1};return v.size()!=1;}\n',encoding='ascii');ctx.run('cl.exe','/nologo','/EHsc','/MT',host,'/Fe:'+str(exe),cwd=w);ctx.run(exe,cwd=w)
        ctx.run(*configure(cmake,ninja,tc,s,b,w,tools),cwd=w)
        if os.name=='nt':
            cache=(w/'out/CMakeCache.txt').read_text(encoding='utf8');expected=(w/'out').as_posix()
            if not any(line.casefold()==('CMAKE_CACHEFILE_DIR:INTERNAL='+expected).casefold() for line in cache.splitlines()):raise RuntimeError('Vulkan CMake lost short build path')
        ctx.run(cmake,'--build',w/'out','--target','avs_diffusion_vulkan291','--parallel',str(cmake_jobs(4)),cwd=w)
        data=(w/'out'/LIB).read_bytes();CPU['validate_elf'](data)
        symbols=subprocess.check_output([str(tools['nm']),'-D','--defined-only',str(w/'out'/LIB)],text=True,errors='replace')
        for symbol in ('avs_diffusion_e11_abi','avs_diffusion_graph_abi','avs_diffusion_e11_backend','avs_diffusion_job290_abi','avs_diffusion_job290','avs_diffusion_video444_290'):
            if not re.search(r'(?m)\b'+symbol+r'\s*$',symbols):raise RuntimeError('Vulkan bridge export missing: '+symbol)
    preserve(ctx.app);(dst/LIB).write_bytes(data);receipt.write_text(json.dumps(record(data,(assets/CPU['LICENSES']).read_bytes()),sort_keys=True),encoding='utf8')
    print('[PASS] Android Vulkan ARM64 library staged; device/model inference not tested',flush=True)

def verify(z):
    names=z.namelist();path='lib/arm64-v8a/'+LIB;rpath='assets/'+RECEIPT
    if names.count(rpath)!=1:raise RuntimeError('Missing/duplicate Vulkan provenance')
    r=json.loads(z.read(rpath));matches=[n for n in names if n.endswith('/'+LIB)]
    if r in ({'status':'not-bundled','reason':'explicit-cpu'},{'status':'not-bundled','reason':'missing-prerequisites'}):
        if matches or mode()=='vulkan' or (mode()=='cpu' and r['reason']!='explicit-cpu'):raise RuntimeError('Vulkan build requested, inconsistent profile or unexpected library present')
        return
    if matches!=[path] or mode()=='cpu':raise RuntimeError('Wrong Vulkan APK ABI/profile')
    data=z.read(path);CPU['validate_elf'](data)
    if r!=record(data,z.read('assets/'+CPU['LICENSES'])):raise RuntimeError('Vulkan APK provenance mismatch')
