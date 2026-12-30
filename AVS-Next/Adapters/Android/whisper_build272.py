"""Avalonia E10d fixed source + NDK CMake route. Fresh verified Git checkout.
Only signed APK includes executable code; models are separate data files.
"""
from build_speed import cmake_jobs
import os, shutil, subprocess, hashlib, json, re, runpy
from pathlib import Path
COMMIT='2eeeba56e9edd762b4b38467bab96c2517163158'
REPO='https://github.com/ggml-org/whisper.cpp.git'
LIB='libavs_whisper_e10d.so'
def prepare(ctx):
    ndk=Path(os.environ.get('ANDROID_NDK_HOME') or os.environ.get('ANDROID_NDK_ROOT') or '')
    toolchain=ndk/'build/cmake/android.toolchain.cmake'
    if not toolchain.is_file():raise RuntimeError('Whisper: Android NDK toolchain missing')
    sdk=Path(os.environ.get('ANDROID_SDK_ROOT') or os.environ.get('ANDROID_HOME') or '')
    suffix='.exe' if os.name=='nt' else ''
    cmakes=sorted((sdk/'cmake').glob('*/bin/cmake'+suffix),reverse=True)
    cmake=next((p for p in cmakes if p.is_file() and p.with_name('ninja'+suffix).is_file()),None)
    if cmake is None:
        c=shutil.which('cmake');n=shutil.which('ninja')
        if not c or not n:raise RuntimeError('Whisper: CMake/Ninja missing; install Android SDK CMake')
        cmake,ninja=Path(c),Path(n)
    else:ninja=cmake.with_name('ninja'+suffix)
    git=ctx.executable('git');work=ctx.work/'whisper272';work.mkdir();src=work/'source';src.mkdir()
    ctx.run(git,'init',cwd=src);ctx.run(git,'-c','core.hooksPath='+os.devnull,'fetch','--depth=1','--no-tags',REPO,COMMIT,cwd=src)
    ctx.run(git,'-c','core.hooksPath='+os.devnull,'checkout','--detach','FETCH_HEAD',cwd=src)
    actual=subprocess.check_output([git,'rev-parse','HEAD'],cwd=src,text=True).strip()
    if actual!=COMMIT or not (src/'include/whisper.h').is_file() or not (src/'LICENSE').is_file():raise RuntimeError('Whisper fixed source identity mismatch')
    base=ctx.source/'Adapters/Android'
    shutil.copy2(base/'AvsWhisperE10d.cpp',work/'AvsWhisperE10d.cpp')
    shutil.copy2(ctx.source/'Core/native_whisper/AvsWhisperJob272.cpp',work/'AvsWhisperJob272.cpp')
    shutil.copy2(base/'WhisperE10d.cmake.txt',work/'CMakeLists.txt')
    out=work/'out';ctx.run(cmake,'-S',work,'-B',out,'-G','Ninja','-DCMAKE_MAKE_PROGRAM='+ninja.as_posix(),'-DCMAKE_TOOLCHAIN_FILE='+toolchain.as_posix(),'-DANDROID_ABI=arm64-v8a','-DANDROID_PLATFORM=android-26','-DANDROID_STL=c++_static','-DCMAKE_BUILD_TYPE=Release','-DAVS_WHISPER_SOURCE='+src.as_posix(),cwd=work)
    ctx.run(cmake,'--build',out,'--target','avs_whisper_e10d','--parallel',str(cmake_jobs(6)),cwd=work)
    binary=out/LIB
    if not binary.is_file():raise RuntimeError('Whisper native library missing')
    with binary.open('rb') as f:h=f.read(20)
    if h[:6]!=b'\x7fELF\x02\x01' or h[18:20]!=b'\xb7\x00':raise RuntimeError('Whisper library is not ARM64 ELF')
    dst=ctx.app/'android/app/src/main/jniLibs/arm64-v8a';dst.mkdir(parents=True,exist_ok=True);shutil.copy2(binary,dst/LIB)
    assets=ctx.app/'android/app/src/main/assets';assets.mkdir(parents=True,exist_ok=True);shutil.copy2(src/'LICENSE',assets/'avs-whisper-LICENSE.txt')
    (assets/'avs-whisper-commit.txt').write_text(COMMIT+'\n',encoding='utf8')
def verify(z):
    path='lib/arm64-v8a/'+LIB
    if not {path,'assets/avs-whisper-LICENSE.txt','assets/avs-whisper-commit.txt'}<=set(z.namelist()) or z.read('assets/avs-whisper-commit.txt').decode().strip()!=COMMIT:raise RuntimeError('APK missing fixed Whisper runtime or provenance')
    with z.open(path) as f:h=f.read(20)
    if h[:6]!=b'\x7fELF\x02\x01' or h[18:20]!=b'\xb7\x00':raise RuntimeError('APK Whisper library is not ARM64 ELF')

GPU_LIB='libavs_whisper_vulkan530.so'
GPU_RECEIPT='avs-whisper530-vulkan.json'
def _gpu_record(data):
    return {'commit':COMMIT,'backend':'vulkan','gpu_abi':530,'sha256':hashlib.sha256(data).hexdigest()}

def prepare_gpu(ctx):
    v=runpy.run_path(str(Path(__file__).with_name('diffusion_build291.py')))
    assets=ctx.app/'android/app/src/main/assets';receipt=assets/GPU_RECEIPT
    dst=ctx.app/'android/app/src/main/jniLibs/arm64-v8a';binary=dst/GPU_LIB
    if binary.exists():raise RuntimeError('Unexpected preexisting Whisper Vulkan library')
    profile=json.loads((assets/v['RECEIPT']).read_text(encoding='utf8'))
    if profile.get('status')=='not-bundled':
        receipt.write_text(json.dumps(profile),encoding='utf8');return
    ndk=Path(os.environ.get('ANDROID_NDK_HOME') or os.environ.get('ANDROID_NDK_ROOT') or '')
    sdk=Path(os.environ.get('ANDROID_SDK_ROOT') or os.environ.get('ANDROID_HOME') or '')
    tools=v['discover'](ndk)
    if not tools:raise RuntimeError('Previously validated Vulkan SDK unavailable')
    cmake,ninja=v['cmake_tools'](sdk);tc=ndk/'build/cmake/android.toolchain.cmake'
    with v['host_environment'](),v['short_root'](ctx.work) as short:
        work=short/'whisper272';out=work/'out-vulkan530'
        # CPU artifact is already built and staged. Only GPU build sees the private proof.
        common=ctx.source/'Core/native_whisper'
        upstream=work/'source/src/whisper.cpp'
        with upstream.open('a',encoding='utf8') as f:f.write('\n#include "AvsWhisperProof530.inc"\n')
        shutil.copy2(common/'AvsWhisperProof530.inc',upstream.parent/'AvsWhisperProof530.inc')
        shutil.copy2(common/'AvsWhisperGpu530.cpp',work/'AvsWhisperGpu530.cpp')
        shutil.copy2(ctx.source/'Adapters/Android/Whisper530.cmake.txt',work/'CMakeLists.txt')
        os.environ['PATH']=os.pathsep.join([str(ninja.parent),str(tools['shader'].parent),os.environ.get('PATH','')])
        args=[cmake,'-S',work,'-B',out,'-G','Ninja','-DCMAKE_MAKE_PROGRAM='+ninja.as_posix(),'-DCMAKE_TOOLCHAIN_FILE='+tc.as_posix(),'-DANDROID_ABI=arm64-v8a','-DANDROID_PLATFORM=android-29','-DANDROID_STL=c++_static','-DCMAKE_BUILD_TYPE=Release','-DAVS_WHISPER_SOURCE='+(work/'source').as_posix(),'-DVulkan_GLSLC_EXECUTABLE='+tools['shader'].as_posix(),'-DVulkan_LIBRARY='+tools['loader'].as_posix(),'-DVulkan_INCLUDE_DIR='+tools['headers'].as_posix()]
        if tools['spirv']:args.append('-DSPIRV-Headers_DIR='+tools['spirv'].as_posix())
        ctx.run(*args,cwd=work);ctx.run(cmake,'--build',out,'--target','avs_whisper_vulkan530','--parallel',str(cmake_jobs(4)),cwd=work)
        candidate=out/GPU_LIB;data=candidate.read_bytes();v['CPU']['validate_elf'](data)
        symbols=subprocess.check_output([str(tools['nm']),'-D','--defined-only',str(candidate)],text=True)
        for symbol in ('avs_whisper_job272_abi','avs_whisper_gpu530_abi','avs_whisper_gpu530','avs_whisper_gpu797'):
            if not re.search(r'(?m)\b'+symbol+r'\s*$',symbols):raise RuntimeError('Whisper Vulkan export missing: '+symbol)
    # Keep the verified binary unchanged by Gradle stripping, as in diffusion291.
    files=[p for p in (ctx.app/'android/app/build.gradle.kts',ctx.app/'android/app/build.gradle') if p.is_file()]
    if len(files)!=1:raise RuntimeError('Expected one Android app Gradle file')
    p=files[0];block='android { packaging { jniLibs { keepDebugSymbols += "**/'+GPU_LIB+'" } } }' if p.suffix=='.kts' else 'android { packaging { jniLibs { keepDebugSymbols += ["**/'+GPU_LIB+'"] } } }'
    p.write_text(p.read_text(encoding='utf8')+'\n'+block+'\n',encoding='utf8');binary.write_bytes(data);receipt.write_text(json.dumps(_gpu_record(data)),encoding='utf8')

def verify_gpu(z):
    path='lib/arm64-v8a/'+GPU_LIB;rpath='assets/'+GPU_RECEIPT;names=z.namelist()
    if names.count(rpath)!=1:raise RuntimeError('Missing Whisper Vulkan receipt')
    r=json.loads(z.read(rpath));profile=json.loads(z.read('assets/avs-diffusion291-vulkan.json'));matches=[n for n in names if n.endswith('/'+GPU_LIB)]
    if profile.get('status')=='not-bundled':
        if matches or r!=profile:raise RuntimeError('Inconsistent Whisper Vulkan omission')
        return
    if matches!=[path]:raise RuntimeError('Missing/duplicate Whisper Vulkan binary')
    data=z.read(path)
    if data[:6]!=b'\x7fELF\x02\x01' or data[16:20]!=b'\x03\x00\xb7\x00' or r!=_gpu_record(data):raise RuntimeError('Invalid Whisper Vulkan binary/provenance')
