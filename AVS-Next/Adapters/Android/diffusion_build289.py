"""Foundation GenerationE11 CPU bridge, bundled in the APK, never downloaded at runtime."""
from build_speed import cmake_jobs
import hashlib, json, os, shutil, struct, subprocess, zipfile
from pathlib import Path
COMMIT='e92e86fb11b3028ac9edaf63d93709801d106b12'
REPO='https://github.com/leejet/stable-diffusion.cpp.git'
LIB='libavs_diffusion_e11.so'
RECEIPT='avs-diffusion289.json'
LICENSES='avs-diffusion289-LICENSES.zip'

def validate_elf(data):
    if len(data)<64 or data[:6]!=b'\x7fELF\x02\x01' or data[16:20]!=b'\x03\x00\xb7\x00':raise RuntimeError('Diffusion must be ARM64 ELF shared library')
    off=struct.unpack_from('<Q',data,32)[0];ents,num=struct.unpack_from('<HH',data,54)
    if ents!=56 or not 1<=num<=128 or off<64 or off+ents*num>len(data):raise RuntimeError('Invalid diffusion ELF program header')
    loads=0
    for i in range(num):
        kind,flags,fo,va,pa,fs,ms,align=struct.unpack_from('<IIQQQQQQ',data,off+i*ents)
        if kind==1:
            loads+=1
            if align<16384 or align&(align-1) or fo%align!=va%align or fs>ms or fo+fs>len(data):raise RuntimeError('Diffusion ELF load alignment/extent invalid')
    if not loads:raise RuntimeError('Diffusion ELF contains no load segment')

def sha(data):return hashlib.sha256(data).hexdigest()

def strip_debug(ndk,source,delivery):
    """Strip DWARF only, before computing the packaging receipt."""
    suffix='.exe' if os.name=='nt' else ''
    tools=sorted((ndk/'toolchains/llvm/prebuilt').glob('*/bin/llvm-strip'+suffix))
    tools=[p for p in tools if p.is_file() and p.with_name('llvm-nm'+suffix).is_file()]
    if len(tools)!=1:raise RuntimeError('Diffusion: expected one NDK llvm-strip/llvm-nm pair')
    strip=tools[0]; nm=strip.with_name('llvm-nm'+suffix)
    validate_elf(source.read_bytes())
    subprocess.run([strip,'--strip-debug','-o',delivery,source],check=True)
    data=delivery.read_bytes();validate_elf(data)
    args=[nm,'-D','--defined-only','--format=posix']
    before=subprocess.check_output([*args,source])
    after=subprocess.check_output([*args,delivery])
    if not before or before!=after:raise RuntimeError('Diffusion dynamic exports changed during debug stripping')
    if len(data)>source.stat().st_size:raise RuntimeError('Diffusion debug stripping enlarged the library')
    return data

def prepare(ctx):
    ndk=Path(os.environ.get('ANDROID_NDK_HOME') or os.environ.get('ANDROID_NDK_ROOT') or '')
    tc=ndk/'build/cmake/android.toolchain.cmake'
    if not tc.is_file():raise RuntimeError('Diffusion: Android NDK missing')
    sdk=Path(os.environ.get('ANDROID_SDK_ROOT') or os.environ.get('ANDROID_HOME') or '')
    suffix='.exe' if os.name=='nt' else ''
    cmake=next((p for p in sorted((sdk/'cmake').glob('*/bin/cmake'+suffix),reverse=True) if p.is_file() and p.with_name('ninja'+suffix).is_file()),None)
    if cmake is None:
        c,n=shutil.which('cmake'),shutil.which('ninja')
        if not c or not n:raise RuntimeError('Diffusion: CMake/Ninja missing')
        cmake,ninja=Path(c),Path(n)
    else:ninja=cmake.with_name('ninja'+suffix)
    work=ctx.work/'diffusion289';work.mkdir();src=work/'source';src.mkdir();git=ctx.executable('git')
    ctx.run(git,'init',cwd=src);ctx.run(git,'remote','add','origin',REPO,cwd=src);ctx.run(git,'-c','core.hooksPath='+os.devnull,'fetch','--depth=1','--no-tags',REPO,COMMIT,cwd=src)
    ctx.run(git,'-c','core.hooksPath='+os.devnull,'checkout','--detach','FETCH_HEAD',cwd=src)
    if subprocess.check_output([git,'rev-parse','HEAD'],cwd=src,text=True).strip()!=COMMIT or not (src/'include/stable-diffusion.h').is_file() or not (src/'LICENSE').is_file():raise RuntimeError('Diffusion fixed source identity mismatch')
    # ggml is an upstream submodule at this revision; use only recorded gitlinks.
    ctx.run(git,'-c','core.hooksPath='+os.devnull,'submodule','update','--init','--recursive','--depth=1',cwd=src)
    status=subprocess.check_output([git,'submodule','status','--recursive'],cwd=src,text=True)
    if any(not line.startswith(' ') for line in status.splitlines()):raise RuntimeError('Diffusion submodule identity mismatch')
    bridge=ctx.source/'Flutter/assets/environment/diffusion';shutil.copy2(ctx.source/'Adapters/Android/Diffusion289.cmake.txt',work/'CMakeLists.txt');shutil.copy2(ctx.source/'Adapters/Android/AvsDiffusionJob289.cpp',work/'AvsDiffusionJob289.cpp')
    out=work/'out';ctx.run(cmake,'-S',work,'-B',out,'-G','Ninja','-DCMAKE_MAKE_PROGRAM='+ninja.as_posix(),'-DCMAKE_TOOLCHAIN_FILE='+tc.as_posix(),'-DANDROID_ABI=arm64-v8a','-DANDROID_PLATFORM=android-26','-DANDROID_STL=c++_static','-DCMAKE_BUILD_TYPE=Release','-DAVS_SD_SOURCE='+src.as_posix(),'-DAVS_BRIDGE='+bridge.as_posix(),cwd=work)
    ctx.run(cmake,'--build',out,'--target','avs_diffusion_e11','--parallel',str(cmake_jobs(4)),cwd=work)
    data=strip_debug(ndk,out/LIB,work/(LIB+'.delivery'))
    dst=ctx.app/'android/app/src/main/jniLibs/arm64-v8a';dst.mkdir(parents=True,exist_ok=True)
    assets=ctx.app/'android/app/src/main/assets';assets.mkdir(parents=True,exist_ok=True)
    with zipfile.ZipFile(assets/LICENSES,'w',zipfile.ZIP_DEFLATED) as z:
        for p in sorted(src.rglob('*')):
            rel=p.relative_to(src)
            if p.is_file() and not p.is_symlink() and '.git' not in rel.parts and p.name.upper().split('.')[0] in ('LICENSE','COPYING','NOTICE'):z.write(p,rel.as_posix())
    preserve_binary(ctx.app)
    (dst/LIB).write_bytes(data)
    (assets/RECEIPT).write_text(json.dumps({'commit':COMMIT,'backend':'cpu','abi':11003,'graphAbi':1,'jobAbi':289,'sha256':sha(data),'licensesSha256':sha((assets/LICENSES).read_bytes())},sort_keys=True),encoding='utf8')

def preserve_binary(app):
    # Keep exact native bytes for APK provenance (AGP Kotlin or Groovy DSL).
    base=app/'android/app';files=[p for p in (base/'build.gradle.kts',base/'build.gradle') if p.is_file()]
    if len(files)!=1:raise RuntimeError('Expected one Android app Gradle file')
    p=files[0];marker='// AVS diffusion289 native provenance';text=p.read_text(encoding='utf8')
    if marker in text:return
    block='android { packaging { jniLibs { keepDebugSymbols += "**/'+LIB+'" } } }' if p.suffix=='.kts' else 'android { packaging { jniLibs { keepDebugSymbols += ["**/'+LIB+'"] } } }'
    p.write_text(text+'\n'+marker+'\n'+block+'\n',encoding='utf8')

def verify(z):
    names=set(z.namelist());path='lib/arm64-v8a/'+LIB
    if not {path,'assets/'+RECEIPT,'assets/'+LICENSES}<=names:raise RuntimeError('APK missing diffusion bridge or provenance')
    data=z.read(path);validate_elf(data);receipt=json.loads(z.read('assets/'+RECEIPT));licenses=z.read('assets/'+LICENSES)
    # The producer already removed debug data; keep its exact verified bytes through Gradle packaging.
    expected={'commit':COMMIT,'backend':'cpu','abi':11003,'graphAbi':1,'jobAbi':289,'sha256':sha(data),'licensesSha256':sha(licenses)}
    if receipt!=expected:raise RuntimeError('APK diffusion receipt mismatch')
    import io
    with zipfile.ZipFile(io.BytesIO(licenses)) as l:
        if 'LICENSE' not in l.namelist() or not l.read('LICENSE') or l.testzip():raise RuntimeError('APK diffusion license missing')
