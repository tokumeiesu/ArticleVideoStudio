"""Build-time iPhoneOS device Whisper. No device-side executable downloads.
Uses the fixed E10d source identity shared with Android and legacy Apple bridge.
"""
from build_speed import cmake_jobs
import hashlib,json,os,plistlib,shutil,subprocess
from pathlib import Path
import ios_ditto as ditto
import ios_python_bundle as legacy
# Same fixed source used by Android272; Apple340 ABI is retained, CPU selected.
COMMIT='2eeeba56e9edd762b4b38467bab96c2517163158'
REPO='https://github.com/ggml-org/whisper.cpp.git'
NAME='AvsWhisper'
REL=Path('Frameworks')/(NAME+'.framework')
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def verify(bundle):
    fw=bundle/REL;binary=fw/NAME
    if any(p.is_symlink() for p in (fw,binary,fw/'Info.plist',fw/'LICENSE.txt',fw/'source.json')):raise ValueError('Linked Whisper framework')
    if not binary.is_file():raise ValueError('Missing iOS Whisper framework')
    h=ditto.native_header(binary.read_bytes())
    if h['filetype']!=6 or h['minimum_os'] is None or h['minimum_os']>0x100000:raise ValueError('Whisper requires iOS device dylib <=16.0')
    if any(not d.startswith(('/usr/lib/','/System/Library/Frameworks/')) for d in h['dependencies']):raise ValueError('Unexpected external Whisper native dependency')
    info=plistlib.loads((fw/'Info.plist').read_bytes())
    if info.get('CFBundleExecutable')!=NAME or info.get('CFBundleSupportedPlatforms')!=['iPhoneOS'] or info.get('CFBundlePackageType')!='FMWK':raise ValueError('Whisper framework metadata mismatch')
    license=fw/'LICENSE.txt';record=json.loads((fw/'source.json').read_text())
    if not license.is_file() or license.stat().st_size==0 or record!={'commit':COMMIT,'backend':'cpu+metal','job_abi':272,'gpu_abi':530,'license_sha256':sha(license)}:raise ValueError('Whisper source provenance mismatch')
    return fw

def prepare(ctx):
    work=ctx.work/'Whisper273';work.mkdir();src=work/'source';src.mkdir();git=ctx.executable('git');cmake=ctx.executable('cmake')
    ctx.run(git,'init',cwd=src)
    ctx.run(git,'-c','core.hooksPath='+os.devnull,'fetch','--depth=1','--no-tags',REPO,COMMIT,cwd=src)
    ctx.run(git,'-c','core.hooksPath='+os.devnull,'checkout','--detach','FETCH_HEAD',cwd=src)
    if subprocess.check_output([git,'rev-parse','HEAD'],cwd=src,text=True).strip()!=COMMIT or not (src/'include/whisper.h').is_file() or not (src/'LICENSE').is_file():raise ValueError('Whisper fixed source identity mismatch')
    base=ctx.source/'Adapters/iOS';shutil.copy2(base/'AvsWhisper340.c',work/'AvsWhisper340.c');shutil.copy2(ctx.source/'Core/native_whisper/AvsWhisperJob272.cpp',work/'AvsWhisperJob272.cpp');shutil.copy2(base/'Whisper273.cmake.txt',work/'CMakeLists.txt')
    common=ctx.source/'Core/native_whisper';upstream=src/'src/whisper.cpp'
    with upstream.open('a',encoding='utf8') as f:f.write('\n#include "AvsWhisperProof530.inc"\n')
    shutil.copy2(common/'AvsWhisperProof530.inc',upstream.parent/'AvsWhisperProof530.inc')
    shutil.copy2(common/'AvsWhisperGpu530.cpp',work/'AvsWhisperGpu530.cpp')
    sdk=subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-path'],text=True).strip()
    if not sdk or not Path(sdk).is_dir():raise ValueError('iPhoneOS SDK unavailable')
    out=work/'out'
    ctx.run(cmake,'-S',work,'-B',out,'-G','Unix Makefiles','-DCMAKE_SYSTEM_NAME=iOS','-DCMAKE_OSX_SYSROOT='+sdk,'-DCMAKE_OSX_ARCHITECTURES=arm64','-DCMAKE_OSX_DEPLOYMENT_TARGET=16.0','-DCMAKE_BUILD_TYPE=Release','-DAVS_WHISPER_SOURCE='+src.as_posix(),cwd=work)
    ctx.run(cmake,'--build',out,'--target',NAME,'--parallel',str(cmake_jobs(6)),cwd=work)
    stage=work/'bundle';info={'CFBundleIdentifier':'org.articlevideo.whisper','CFBundleName':NAME,'CFBundleExecutable':NAME,'CFBundlePackageType':'FMWK','CFBundleVersion':'273','CFBundleShortVersionString':'1.0','CFBundleSupportedPlatforms':['iPhoneOS'],'MinimumOSVersion':'16.0'}
    binary=legacy.framework(stage,NAME,out/NAME,info);license=binary.parent/'LICENSE.txt';shutil.copy2(src/'LICENSE',license)
    (binary.parent/'source.json').write_text(json.dumps({'commit':COMMIT,'backend':'cpu+metal','job_abi':272,'gpu_abi':530,'license_sha256':sha(license)},sort_keys=True),encoding='utf8')
    verify(stage)
    symbols=subprocess.check_output(['xcrun','nm','-gU',str(binary)],text=True)
    if not all(any(line.split()[-1:]==[symbol] for line in symbols.splitlines()) for symbol in ('_avs_whisper_job272','_avs_whisper_job272_abi','_avs_whisper_gpu530','_avs_whisper_gpu530_abi','_avs_whisper_job797','_avs_whisper_gpu797')):raise ValueError('Whisper job ABI exports missing')
    ids=subprocess.check_output(['xcrun','otool','-D',str(binary)],text=True).splitlines()
    if '@rpath/AvsWhisper.framework/AvsWhisper' not in [line.strip() for line in ids]:raise ValueError('Whisper framework install name mismatch')

def attach(ctx,bundle):
    stage=ctx.work/'Whisper273/bundle';source=verify(stage);dst=bundle/REL;dst.parent.mkdir(exist_ok=True)
    if dst.exists():raise ValueError('Whisper framework collision')
    shutil.copytree(source,dst)
    for p in source.iterdir():
        if sha(p)!=sha(dst/p.name):raise ValueError('Whisper framework copy mismatch')
    verify(bundle)
    print('[PASS] iOS Whisper device framework attached before signing',flush=True)
