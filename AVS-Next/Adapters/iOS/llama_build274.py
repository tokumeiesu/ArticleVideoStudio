"""Build-time iPhoneOS device Llama. No device-side executable downloads.
Uses the fixed E10/b6500 source identity shared with Android.
"""
from build_speed import cmake_jobs
import hashlib,json,os,plistlib,shutil,subprocess
from pathlib import Path
import ios_ditto as ditto
import ios_python_bundle as legacy
# Avalonia b6500 fixed commit; common E10 CPU/Metal bridge on both mobile targets.
COMMIT='a7a98e0fffed794396b3fbad4dcdbbc184963645'
REPO='https://github.com/ggml-org/llama.cpp.git'
NAME='AvsLlama'
REL=Path('Frameworks')/(NAME+'.framework')
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def verify(bundle):
    fw=bundle/REL;binary=fw/NAME
    if any(p.is_symlink() for p in (fw,binary,fw/'Info.plist',fw/'LICENSE.txt',fw/'source.json')):raise ValueError('Linked Llama framework')
    if not binary.is_file():raise ValueError('Missing iOS Llama framework')
    h=ditto.native_header(binary.read_bytes())
    if h['filetype']!=6 or h['minimum_os'] is None or h['minimum_os']>0x100000:raise ValueError('Llama requires iOS device dylib <=16.0')
    if any(not d.startswith(('/usr/lib/','/System/Library/Frameworks/')) for d in h['dependencies']):raise ValueError('Unexpected external Llama native dependency')
    info=plistlib.loads((fw/'Info.plist').read_bytes())
    if info.get('CFBundleExecutable')!=NAME or info.get('CFBundleSupportedPlatforms')!=['iPhoneOS'] or info.get('CFBundlePackageType')!='FMWK':raise ValueError('Llama framework metadata mismatch')
    license=fw/'LICENSE.txt';record=json.loads((fw/'source.json').read_text())
    if not license.is_file() or license.stat().st_size==0 or record!={'commit':COMMIT,'backend':'cpu+metal','job_abi':274,'gpu_abi':529,'license_sha256':sha(license)}:raise ValueError('Llama source provenance mismatch')
    return fw

def prepare(ctx):
    work=ctx.work/'Llama274';work.mkdir();src=work/'source';src.mkdir();git=ctx.executable('git');cmake=ctx.executable('cmake')
    ctx.run(git,'init',cwd=src)
    ctx.run(git,'-c','core.hooksPath='+os.devnull,'fetch','--depth=1','--no-tags',REPO,COMMIT,cwd=src)
    ctx.run(git,'-c','core.hooksPath='+os.devnull,'checkout','--detach','FETCH_HEAD',cwd=src)
    if subprocess.check_output([git,'rev-parse','HEAD'],cwd=src,text=True).strip()!=COMMIT or not (src/'include/llama.h').is_file() or not (src/'LICENSE').is_file():raise ValueError('Llama fixed source identity mismatch')
    base=ctx.source/'Adapters/iOS';shutil.copy2(ctx.source/'Core/native_llama/AvsAiE10.cpp',work/'AvsAiE10.cpp');shutil.copy2(ctx.source/'Core/native_llama/AvsLlamaUtf8800.h',work/'AvsLlamaUtf8800.h');shutil.copy2(ctx.source/'Core/native_llama/AvsLlamaChat801.h',work/'AvsLlamaChat801.h');shutil.copy2(ctx.source/'Core/native_llama/AvsLlamaJob274.cpp',work/'AvsLlamaJob274.cpp');shutil.copy2(base/'Llama274.cmake.txt',work/'CMakeLists.txt')
    sdk=subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-path'],text=True).strip()
    if not sdk or not Path(sdk).is_dir():raise ValueError('iPhoneOS SDK unavailable')
    out=work/'out'
    ctx.run(cmake,'-S',work,'-B',out,'-G','Unix Makefiles','-DCMAKE_SYSTEM_NAME=iOS','-DCMAKE_OSX_SYSROOT='+sdk,'-DCMAKE_OSX_ARCHITECTURES=arm64','-DCMAKE_OSX_DEPLOYMENT_TARGET=16.0','-DCMAKE_BUILD_TYPE=Release','-DAVS_LLAMA_SOURCE='+src.as_posix(),cwd=work)
    ctx.run(cmake,'--build',out,'--target',NAME,'--parallel',str(cmake_jobs(6)),cwd=work)
    stage=work/'bundle';info={'CFBundleIdentifier':'org.articlevideo.llama','CFBundleName':NAME,'CFBundleExecutable':NAME,'CFBundlePackageType':'FMWK','CFBundleVersion':'274','CFBundleShortVersionString':'1.0','CFBundleSupportedPlatforms':['iPhoneOS'],'MinimumOSVersion':'16.0'}
    binary=legacy.framework(stage,NAME,out/NAME,info);license=binary.parent/'LICENSE.txt';shutil.copy2(src/'LICENSE',license)
    (binary.parent/'source.json').write_text(json.dumps({'commit':COMMIT,'backend':'cpu+metal','job_abi':274,'gpu_abi':529,'license_sha256':sha(license)},sort_keys=True),encoding='utf8')
    verify(stage)
    symbols=subprocess.check_output(['xcrun','nm','-gU',str(binary)],text=True)
    if not all(any(line.split()[-1:]==[symbol] for line in symbols.splitlines()) for symbol in ('_avs_llama_job274','_avs_llama_job274_abi','_avs_llama_gpu529','_avs_llama_gpu529_abi','_avs_llama_context551','_avs_llama_context551_abi')):raise ValueError('Llama job ABI exports missing')
    ids=subprocess.check_output(['xcrun','otool','-D',str(binary)],text=True).splitlines()
    if '@rpath/AvsLlama.framework/AvsLlama' not in [line.strip() for line in ids]:raise ValueError('Llama framework install name mismatch')

def attach(ctx,bundle):
    stage=ctx.work/'Llama274/bundle';source=verify(stage);dst=bundle/REL;dst.parent.mkdir(exist_ok=True)
    if dst.exists():raise ValueError('Llama framework collision')
    shutil.copytree(source,dst)
    for p in source.iterdir():
        if sha(p)!=sha(dst/p.name):raise ValueError('Llama framework copy mismatch')
    verify(bundle)
    print('[PASS] iOS Llama device framework attached before signing',flush=True)
