"""Next adapter integration of Avalonia's pinned Android CPython staging.
The signed APK supplies executable libraries; no device-side download of code.
"""
import hashlib, json, os, re, shutil, tempfile, urllib.request, zipfile
from pathlib import Path
from python_stage263 import stage, SHA, URL
import torch_bundle498
import torch_acquire499

LIMIT=64*1024*1024
ASSET='avs-python-e10a.zip'

def digest(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()

def acquire(cache):
    cache.mkdir(parents=True,exist_ok=True);target=cache/'python-3.14.10-aarch64-linux-android.tar.gz'
    if target.is_file():
        if target.stat().st_size>LIMIT or digest(target)!=SHA:raise ValueError('Cached Android CPython archive corrupt: '+str(target))
        return target
    fd,tmp=tempfile.mkstemp(dir=cache,suffix='.partial');part=Path(tmp)
    try:
        with os.fdopen(fd,'wb') as out,urllib.request.urlopen(URL,timeout=60) as source:
            if source.geturl()!=URL:raise ValueError('Unexpected Android CPython download location')
            total=0
            while data:=source.read(65536):
                total+=len(data)
                if total>LIMIT:raise ValueError('Android CPython download limit')
                out.write(data)
        if digest(part)!=SHA:raise ValueError('Android CPython archive SHA256 mismatch')
        part.replace(target);return target
    finally:part.unlink(missing_ok=True)

def prepare(ctx):
    base=ctx.source/'Adapters/Android';cache=ctx.source.parent/'RuntimeCache/AndroidPython263'
    archive=acquire(cache);out=ctx.work/'android-python263';stage(archive,out,base/'avs_worker_e10a.py')
    torch_report= torch_acquire499.prepare(ctx,out/ASSET)
    (ctx.work/'torch499-build.json').write_text(json.dumps(dict(packaged=torch_report is not None, runtimeVerified=False, id=torch_report['id'] if torch_report else None, wheels=torch_report['wheels'] if torch_report else [], sourceBuild=torch_report.get('source_build') if torch_report else None),indent=2),encoding='utf8')
    ndk=os.environ.get('ANDROID_NDK_HOME') or os.environ.get('ANDROID_NDK_ROOT')
    if not ndk:raise RuntimeError('Android NDK path missing')
    compilers=[p for d in (Path(ndk)/'toolchains/llvm/prebuilt').iterdir() for p in (d/'bin/clang',d/'bin/clang.exe') if p.is_file()]
    if len(compilers)!=1:raise RuntimeError('Expected one NDK clang')
    lib=out/'lib';bridge=lib/'libavs_python_validation.so'
    ctx.run(compilers[0],'--target=aarch64-linux-android26','-shared','-fPIC','-O2','-fvisibility=hidden','-Wl,-z,max-page-size=16384','-Wl,--no-undefined','-DAVS_PRIVATE_HOME','-DAVS_PY_MINOR="3.14"','-I'+str(out/'include/python3.14'),ctx.core/'embedded_python/bridge.c','-L'+str(lib),'-lpython3.14','-o',bridge,cwd=ctx.core)
    if not bridge.is_file():raise RuntimeError('Android CPython bridge not built')
    activity=next((ctx.app/'android/app/src/main/kotlin').rglob('MainActivity.kt'))
    package=re.search(r'^package ([a-zA-Z0-9_.]+)\s*$',activity.read_text(encoding='utf8'),re.M)[1]
    probe=lib/'libavs_comfy_probe496.so'
    ctx.run(compilers[0],'--target=aarch64-linux-android26','-shared','-fPIC','-O2','-fvisibility=hidden','-Wl,-z,max-page-size=16384','-Wl,--no-undefined','-DAVS_JNI_CLASS="'+package.replace('.','/')+'/AvsComfyProbeService496"',base/'AvsComfyProbe496.c','-L'+str(lib),'-lavs_python_validation','-o',probe,cwd=ctx.core)
    if not probe.is_file():raise RuntimeError('Android Comfy probe bridge not built')
    dst=ctx.app/'android/app/src/main/jniLibs/arm64-v8a';dst.mkdir(parents=True,exist_ok=True)
    for p in lib.glob('*.so'):shutil.copy2(p,dst/p.name)
    assets=ctx.app/'android/app/src/main/assets';assets.mkdir(parents=True,exist_ok=True)
    shutil.copy2(out/ASSET,assets/ASSET)
    # A manifest covers the ZIP contents as well as the packed ZIP itself.
    with zipfile.ZipFile(out/ASSET) as z:
        records=[]
        for n in sorted(z.namelist()):
            with z.open(n) as f:records.append(hashlib.file_digest(f,'sha256').hexdigest()+'  '+n)
    (assets/(ASSET+'.sha256')).write_text(digest(out/ASSET)+'\n'+'\n'.join(records)+'\n',encoding='utf8')
    print('[PASS] Android CPython archive staged and bridge built (not device tested)')

def verify(z):
    names=set(z.namelist());required={'lib/arm64-v8a/libpython3.14.so','lib/arm64-v8a/libavs_python_validation.so','lib/arm64-v8a/libavs_comfy_probe496.so','assets/'+ASSET,'assets/'+ASSET+'.sha256'}
    if not required<=names:raise RuntimeError('APK missing embedded Python: '+str(required-names))
    hashes=z.read('assets/'+ASSET+'.sha256').decode('utf8').splitlines()
    with z.open('assets/'+ASSET) as f:
        if not hashes or hashlib.file_digest(f,'sha256').hexdigest()!=hashes[0]:raise RuntimeError('APK Python asset hash mismatch')
