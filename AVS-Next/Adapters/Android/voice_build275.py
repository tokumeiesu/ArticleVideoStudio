"""Reuse the exact Avalonia E10d staging script and pinned release digests."""
import hashlib, importlib.util, os, shutil, subprocess, sys, zipfile
from pathlib import Path
ASSET='avs-voice-dict-e10d.zip'
LIBS=('libvoicevox_core.so','libvoicevox_onnxruntime.so','libavs_voice275.so')
def load(path,name):
    before=sys.dont_write_bytecode;sys.dont_write_bytecode=True
    try:
        spec=importlib.util.spec_from_file_location(name,path);m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m);return m
    finally:sys.dont_write_bytecode=before
def digest(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def prepare(ctx):
    base=ctx.source/'Adapters/Android';legacy=load(base/'voice_stage275.py','voice_stage275');fetch=load(ctx.source/'Flutter/assets/environment/llama_install.py','voice_fetch275').fetch
    cache=ctx.source.parent/'RuntimeCache/AndroidVoice275';cache.mkdir(parents=True,exist_ok=True)
    specs=[('https://github.com/VOICEVOX/voicevox_core/releases/download/0.16.4/voicevox_core-android-arm64-0.16.4.zip',legacy.CORE_SHA),('https://github.com/VOICEVOX/onnxruntime-builder/releases/download/voicevox_onnxruntime-1.23.2/voicevox_onnxruntime-android-arm64-1.23.2.tgz',legacy.ORT_SHA),('https://github.com/r9y9/open_jtalk/releases/download/v1.11.1/open_jtalk_dic_utf_8-1.11.tar.gz',legacy.DICT_SHA)]
    paths=[]
    for url,sha in specs:
        p=cache/url.rsplit('/',1)[1];fetch(url,sha,p);paths.append(p)
    work=ctx.work/'voice275';work.mkdir();ctx.run(sys.executable,'-B',base/'voice_stage275.py','--core',paths[0],'--ort',paths[1],'--dict',paths[2],'--adapter',work,cwd=work)
    native=work/'NativeE10d/arm64-v8a';ndk=os.environ.get('ANDROID_NDK_HOME') or os.environ.get('ANDROID_NDK_ROOT');
    if not ndk:raise RuntimeError('VOICEVOX NDK missing')
    compilers=[p for d in (Path(ndk)/'toolchains/llvm/prebuilt').iterdir() for p in (d/'bin/clang',d/'bin/clang.exe') if p.is_file()]
    if len(compilers)!=1:raise RuntimeError('Expected one NDK clang')
    header=load(ctx.core/'native_voice/ort_header278.py','ort_header278').prepare(ctx.source.parent/'RuntimeCache')
    ctx.run(compilers[0],'--target=aarch64-linux-android26','-shared','-fPIC','-O2','-fvisibility=hidden','-Wl,-z,max-page-size=16384','-Wl,--no-undefined',ctx.core/'native_voice/voice275.c',ctx.core/'native_voice/bert278.c',ctx.core/'native_voice/acoustic279.c','-I'+str(header),'-ldl','-lm','-L'+str(native),'-lvoicevox_core','-o',native/LIBS[2],cwd=work)
    # Verify the actual new library before publishing it to the APK staging directory.
    nm=compilers[0].with_name('llvm-nm'+compilers[0].suffix)
    if not nm.is_file():raise RuntimeError('VOICEVOX NDK llvm-nm missing')
    verify_bridge_symbols(subprocess.check_output([str(nm),'-D','--defined-only',str(native/LIBS[2])],text=True))
    dst=ctx.app/'android/app/src/main/jniLibs/arm64-v8a';dst.mkdir(parents=True,exist_ok=True)
    for name in LIBS:legacy.elf((native/name).read_bytes());shutil.copy2(native/name,dst/name)
    assets=ctx.app/'android/app/src/main/assets';assets.mkdir(parents=True,exist_ok=True);shutil.copy2(work/'Assets'/ASSET,assets/ASSET)
    for name in ('VOICEVOX-LICENSES.zip','VOICEVOX-LICENSE-SOURCES.txt'):shutil.copy2(work/'NativeE10d'/name,assets/name)
    with zipfile.ZipFile(assets/ASSET) as z:records=[hashlib.sha256(z.read(n)).hexdigest()+'  '+n for n in sorted(z.namelist())]
    (assets/(ASSET+'.sha256')).write_text(digest(assets/ASSET)+'\n'+'\n'.join(records)+'\n',encoding='utf8')
def verify_bridge_symbols(text):
    names={line.split()[-1] for line in text.splitlines() if len(line.split())>=3}
    required={'avs_aivis_bert278_'+suffix for suffix in ('abi','run','align')}|{'avs_aivis_bert301_batch','avs_aivis_bert768_batch','avs_aivis300_batch','avs_aivis279_run','avs_aivis279_abi'}
    if not required<=names:raise RuntimeError('VOICEVOX/BERT/AIVMX missing exports: '+', '.join(sorted(required-names)))
def verify(z):
    required={'lib/arm64-v8a/'+n for n in LIBS}|{'assets/'+ASSET,'assets/'+ASSET+'.sha256','assets/VOICEVOX-LICENSES.zip','assets/VOICEVOX-LICENSE-SOURCES.txt'}
    if not required<=set(z.namelist()):raise RuntimeError('APK missing VOICEVOX assets')
    for name in LIBS:
        with z.open('lib/arm64-v8a/'+name) as f:h=f.read(20)
        if h[:6]!=b'\x7fELF\x02\x01' or h[16:20]!=b'\x03\x00\xb7\x00':raise RuntimeError('VOICEVOX not ARM64 ELF')
    if hashlib.sha256(z.read('assets/'+ASSET)).hexdigest()!=z.read('assets/'+ASSET+'.sha256').decode().splitlines()[0]:raise RuntimeError('VOICEVOX dictionary asset hash mismatch')
