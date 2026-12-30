"""Avalonia E10 fixed source + NDK CMake route. Fresh verified Git checkout.
Only signed APK includes executable code; models are separate data files.
"""
from build_speed import cmake_jobs
import os, shutil, subprocess, runpy, json, hashlib, re, tempfile
from pathlib import Path
COMMIT='a7a98e0fffed794396b3fbad4dcdbbc184963645'
REPO='https://github.com/ggml-org/llama.cpp.git'
LIB='libavs_llama274.so'
def checkout_source(ctx,git,src,repo=REPO,commit=COMMIT):
    """Cache pinned Git objects, not build outputs or unpacked sources."""
    from build_speed import build_cache_root, linked, lock
    root=build_cache_root(ctx.source)
    hooks='core.hooksPath='+os.devnull
    ref='refs/avs/pinned'
    remote=repo
    if root is not None:
        bucket=root/'android-llama-source-v1'
        if linked(bucket):raise RuntimeError('Linked Llama source cache')
        bucket.mkdir(exist_ok=True)
        key=hashlib.sha256((repo+'\n'+commit).encode()).hexdigest()
        bare=bucket/(key+'.git'); guard=bucket/(key+'.lock')
        if linked(bare) or linked(guard):raise RuntimeError('Linked Llama cache entry')
        with lock(guard):
            if not bare.exists():
                with tempfile.TemporaryDirectory(prefix='.llama-',dir=bucket) as temp:
                    incoming=Path(temp)/'source.git'
                    ctx.run(git,'-c',hooks,'init','--bare',incoming,cwd=bucket)
                    ctx.run(git,'-c',hooks,'--git-dir='+str(incoming),'fetch','--depth=1','--no-tags',repo,commit+':'+ref,cwd=bucket)
                    ctx.run(git,'-c',hooks,'--git-dir='+str(incoming),'fsck','--strict',cwd=bucket)
                    incoming.rename(bare)
                print('[CACHE] Llama pinned source stored',flush=True)
            opts=[git,'-c',hooks,'--git-dir='+str(bare)]
            try:
                if any(linked(p) for p in bare.rglob('*')) or (bare/'objects/info/alternates').exists():
                    raise ValueError('Unsealed Llama source cache')
                actual=subprocess.check_output([*opts,'rev-parse',ref],cwd=bucket,text=True,stderr=subprocess.DEVNULL).strip()
                if actual!=commit:raise ValueError('Wrong Llama source cache commit')
                subprocess.run([*opts,'fsck','--strict'],cwd=bucket,check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
                remote=bare.as_uri()
                print('[CACHE] Llama pinned source verified; local fetch',flush=True)
            except (OSError,subprocess.CalledProcessError,ValueError):
                print('[WARN] Invalid Llama source cache; fetching fixed upstream directly',flush=True)
    ctx.run(git,'init',cwd=src)
    ctx.run(git,'-c',hooks,'fetch','--depth=1','--no-tags',remote,commit,cwd=src)
    ctx.run(git,'-c',hooks,'checkout','--detach','FETCH_HEAD',cwd=src)

def prepare(ctx):
    ndk=Path(os.environ.get('ANDROID_NDK_HOME') or os.environ.get('ANDROID_NDK_ROOT') or '')
    toolchain=ndk/'build/cmake/android.toolchain.cmake'
    if not toolchain.is_file():raise RuntimeError('Llama: Android NDK toolchain missing')
    sdk=Path(os.environ.get('ANDROID_SDK_ROOT') or os.environ.get('ANDROID_HOME') or '')
    suffix='.exe' if os.name=='nt' else ''
    cmakes=sorted((sdk/'cmake').glob('*/bin/cmake'+suffix),reverse=True)
    cmake=next((p for p in cmakes if p.is_file() and p.with_name('ninja'+suffix).is_file()),None)
    if cmake is None:
        c=shutil.which('cmake');n=shutil.which('ninja')
        if not c or not n:raise RuntimeError('Llama: CMake/Ninja missing; install Android SDK CMake')
        cmake,ninja=Path(c),Path(n)
    else:ninja=cmake.with_name('ninja'+suffix)
    git=ctx.executable('git');work=ctx.work/'llama274';work.mkdir();src=work/'source';src.mkdir()
    checkout_source(ctx,git,src)
    actual=subprocess.check_output([git,'rev-parse','HEAD'],cwd=src,text=True).strip()
    if actual!=COMMIT or not (src/'include/llama.h').is_file() or not (src/'LICENSE').is_file():raise RuntimeError('Llama fixed source identity mismatch')
    base=ctx.source/'Adapters/Android'
    shutil.copy2(ctx.source/'Core/native_llama/AvsAiE10.cpp',work/'AvsAiE10.cpp')
    shutil.copy2(ctx.source/'Core/native_llama/AvsLlamaUtf8800.h',work/'AvsLlamaUtf8800.h')
    shutil.copy2(ctx.source/'Core/native_llama/AvsLlamaChat801.h',work/'AvsLlamaChat801.h')
    shutil.copy2(ctx.source/'Core/native_llama/AvsLlamaJob274.cpp',work/'AvsLlamaJob274.cpp')
    shutil.copy2(base/'Llama274.cmake.txt',work/'CMakeLists.txt')
    out=work/'out';ctx.run(cmake,'-S',work,'-B',out,'-G','Ninja','-DCMAKE_MAKE_PROGRAM='+ninja.as_posix(),'-DCMAKE_TOOLCHAIN_FILE='+toolchain.as_posix(),'-DANDROID_ABI=arm64-v8a','-DANDROID_PLATFORM=android-26','-DANDROID_STL=c++_static','-DCMAKE_BUILD_TYPE=Release','-DAVS_LLAMA_SOURCE='+src.as_posix(),cwd=work)
    ctx.run(cmake,'--build',out,'--target','avs_llama274','--parallel',str(cmake_jobs(6)),cwd=work)
    binary=out/LIB
    if not binary.is_file():raise RuntimeError('Llama native library missing')
    with binary.open('rb') as f:h=f.read(20)
    if h[:6]!=b'\x7fELF\x02\x01' or h[16:20]!=b'\x03\x00\xb7\x00':raise RuntimeError('Llama library is not ARM64 ELF')
    dst=ctx.app/'android/app/src/main/jniLibs/arm64-v8a';dst.mkdir(parents=True,exist_ok=True);shutil.copy2(binary,dst/LIB)
    assets=ctx.app/'android/app/src/main/assets';assets.mkdir(parents=True,exist_ok=True);shutil.copy2(src/'LICENSE',assets/'avs-llama-LICENSE.txt')
    (assets/'avs-llama-commit.txt').write_text(COMMIT+'\n',encoding='utf8')
def verify(z):
    path='lib/arm64-v8a/'+LIB
    if not {path,'assets/avs-llama-LICENSE.txt','assets/avs-llama-commit.txt'}<=set(z.namelist()) or z.read('assets/avs-llama-commit.txt').decode().strip()!=COMMIT:raise RuntimeError('APK missing fixed Llama runtime or provenance')
    with z.open(path) as f:h=f.read(20)
    if h[:6]!=b'\x7fELF\x02\x01' or h[16:20]!=b'\x03\x00\xb7\x00':raise RuntimeError('APK Llama library is not ARM64 ELF')

GPU_LIB='libavs_llama_vulkan529.so'
GPU_RECEIPT='avs-llama529-vulkan.json'
def _gpu_record(data):
    return {'commit':COMMIT,'backend':'vulkan','gpu_abi':529,'sha256':hashlib.sha256(data).hexdigest()}

def prepare_gpu(ctx):
    v=runpy.run_path(str(Path(__file__).with_name('diffusion_build291.py')))
    assets=ctx.app/'android/app/src/main/assets';receipt=assets/GPU_RECEIPT
    dst=ctx.app/'android/app/src/main/jniLibs/arm64-v8a';binary=dst/GPU_LIB
    if binary.exists():raise RuntimeError('Unexpected preexisting Llama Vulkan library')
    profile=json.loads((assets/v['RECEIPT']).read_text(encoding='utf8'))
    if profile.get('status')=='not-bundled':
        receipt.write_text(json.dumps(profile),encoding='utf8');return
    ndk=Path(os.environ.get('ANDROID_NDK_HOME') or os.environ.get('ANDROID_NDK_ROOT') or '')
    sdk=Path(os.environ.get('ANDROID_SDK_ROOT') or os.environ.get('ANDROID_HOME') or '')
    tools=v['discover'](ndk)
    if not tools:raise RuntimeError('Previously validated Vulkan SDK unavailable')
    cmake,ninja=v['cmake_tools'](sdk);tc=ndk/'build/cmake/android.toolchain.cmake'
    with v['host_environment'](),v['short_root'](ctx.work) as short:
        work=short/'llama274';out=work/'out-vulkan529'
        os.environ['PATH']=os.pathsep.join([str(ninja.parent),str(tools['shader'].parent),os.environ.get('PATH','')])
        args=[cmake,'-S',work,'-B',out,'-G','Ninja','-DCMAKE_MAKE_PROGRAM='+ninja.as_posix(),'-DCMAKE_TOOLCHAIN_FILE='+tc.as_posix(),'-DANDROID_ABI=arm64-v8a','-DANDROID_PLATFORM=android-29','-DANDROID_STL=c++_static','-DCMAKE_BUILD_TYPE=Release','-DAVS_LLAMA_SOURCE='+(work/'source').as_posix(),'-DAVS_LLAMA_VULKAN529=ON','-DVulkan_GLSLC_EXECUTABLE='+tools['shader'].as_posix(),'-DVulkan_LIBRARY='+tools['loader'].as_posix(),'-DVulkan_INCLUDE_DIR='+tools['headers'].as_posix()]
        if tools['spirv']:args.append('-DSPIRV-Headers_DIR='+tools['spirv'].as_posix())
        ctx.run(*args,cwd=work);ctx.run(cmake,'--build',out,'--target','avs_llama_vulkan529','--parallel',str(cmake_jobs(4)),cwd=work)
        candidate=out/GPU_LIB;data=candidate.read_bytes();v['CPU']['validate_elf'](data)
        symbols=subprocess.check_output([str(tools['nm']),'-D','--defined-only',str(candidate)],text=True)
        for symbol in ('avs_llama_job274_abi','avs_llama_gpu529_abi','avs_llama_gpu529','avs_llama_context551','avs_llama_context551_abi'):
            if not re.search(r'(?m)\b'+symbol+r'\s*$',symbols):raise RuntimeError('Llama Vulkan export missing: '+symbol)
    # Keep the verified binary unchanged by Gradle stripping, as in diffusion291.
    files=[p for p in (ctx.app/'android/app/build.gradle.kts',ctx.app/'android/app/build.gradle') if p.is_file()]
    if len(files)!=1:raise RuntimeError('Expected one Android app Gradle file')
    p=files[0];block='android { packaging { jniLibs { keepDebugSymbols += "**/'+GPU_LIB+'" } } }' if p.suffix=='.kts' else 'android { packaging { jniLibs { keepDebugSymbols += ["**/'+GPU_LIB+'"] } } }'
    p.write_text(p.read_text(encoding='utf8')+'\n'+block+'\n',encoding='utf8');binary.write_bytes(data);receipt.write_text(json.dumps(_gpu_record(data)),encoding='utf8')

def verify_gpu(z):
    path='lib/arm64-v8a/'+GPU_LIB;rpath='assets/'+GPU_RECEIPT;names=z.namelist()
    if names.count(rpath)!=1:raise RuntimeError('Missing Llama Vulkan receipt')
    r=json.loads(z.read(rpath));profile=json.loads(z.read('assets/avs-diffusion291-vulkan.json'));matches=[n for n in names if n.endswith('/'+GPU_LIB)]
    if profile.get('status')=='not-bundled':
        if matches or r!=profile:raise RuntimeError('Inconsistent Llama Vulkan omission')
        return
    if matches!=[path]:raise RuntimeError('Missing/duplicate Llama Vulkan binary')
    data=z.read(path)
    if data[:6]!=b'\x7fELF\x02\x01' or data[16:20]!=b'\x03\x00\xb7\x00' or r!=_gpu_record(data):raise RuntimeError('Invalid Llama Vulkan binary/provenance')
