"""Rebuild the old pointer-returning ABI from a pinned OpenUtau source revision."""
import base64, hashlib, importlib.util, json, os, pathlib, re, shutil, subprocess, tarfile, tempfile
P=pathlib.Path(__file__).resolve().parent
COMMIT='c71fdb65a1d25521fcbdfbb108e51fb276c9159e'
ABSL_URL='https://github.com/abseil/abseil-cpp/releases/download/20240116.1/abseil-cpp-20240116.1.tar.gz'
ABSL_SHA=base64.b64decode('PHQyBN94NmrS6vI21mMdg/a8ko0XBd0AALhy5Ttz3Go=').hex()
spec=importlib.util.spec_from_file_location('modern_worldline',P/'Build-Worldline-E10d2e.py');common=importlib.util.module_from_spec(spec);spec.loader.exec_module(common)
REQUIRED={'F0','DecodeMgc','DecodeBap','WorldSynthesis','Resample','PhraseSynthNew','PhraseSynthDelete','PhraseSynthAddRequest','PhraseSynthSetCurves','PhraseSynthSynth','AvsMobFreeDouble','AvsMobFreeFloat','AvsMobBapSize'}

def verify(tool,lib):
    import struct
    raw=lib.read_bytes()
    if len(raw)<64 or raw[:6]!=b'\x7fELF\x02\x01' or struct.unpack_from('<HH',raw,16)!=(3,183):raise ValueError('legacy build is not ARM64 ELF')
    out=subprocess.check_output([str(tool),'-d','--dyn-syms','-l','-W',str(lib)],text=True,errors='replace',timeout=40)
    needed=set(re.findall(r'\(NEEDED\).*?\[(.*?)\]',out)); allowed={'libc.so','libm.so','libdl.so','liblog.so','libandroid.so'}
    if needed-allowed:raise ValueError('unexpected Mobile Worldline dependencies: '+str(needed-allowed))
    loads=[l.split() for l in out.splitlines() if l.lstrip().startswith('LOAD ')]
    if not loads or any(int(l[-1],16)<16384 or (int(l[1],16)-int(l[2],16))%16384 for l in loads):raise ValueError('legacy LOAD segments not 16KiB compatible')
    exports={c[7].split('@')[0] for l in out.splitlines() if len(c:=l.split())>=8 and c[0].endswith(':') and c[4] in ('GLOBAL','WEAK') and c[6]!='UND'}
    if REQUIRED-exports or {'F0FrameCount','WorldSynthesisSampleCount'}&exports:raise ValueError('legacy ABI export mismatch: '+str(REQUIRED-exports))
    if re.findall(r'\(SONAME\).*?\[(.*?)\]',out)!=['libavs_mobwl.so']:raise ValueError('legacy SONAME mismatch')
    return common.sha(lib)

def extract_absl(archive,dest):
    with tarfile.open(archive,'r:gz') as t:
        members=t.getmembers(); seen=set(); total=0
        if len(members)>30000:raise ValueError('Abseil archive entry count')
        for m in members:
            raw=m.name; path=pathlib.PurePosixPath(raw); key=str(path).casefold()
            if not path.parts or path.parts[0]!='abseil-cpp-20240116.1' or path.is_absolute() or '..' in path.parts or '\\' in raw or ':' in raw or key in seen or not (m.isfile() or m.isdir()):raise ValueError('unsafe Abseil archive entry '+repr(raw))
            seen.add(key);total+=m.size
            if total>256*1024*1024:raise ValueError('Abseil archive too large')
        t.extractall(dest,filter='data')

def checked_replace(text,old,new):
    if text.count(old)!=1:raise ValueError('pinned source patch anchor mismatch: '+old)
    return text.replace(old,new,1)

def patch_source(src):
    f=src/'worldline/worldline.cpp';s=f.read_text(encoding='utf-8')
    # Allocation ownership is explicitly paired with the C++ allocator.
    s=checked_replace(s,'*f0 = new double[f0_length];\n      return f0_length;', '*f0 = new double[f0_length]();\n      return f0_length;')
    s=checked_replace(s,'delete[] sp2d;', 'delete[] sp2d;\n  delete[] mgc2d;')
    s=checked_replace(s,'delete[] ap2d;', 'delete[] ap2d;\n  delete[] bap2d;')
    f.write_text(s,encoding='utf-8')
    f=src/'worldline/classic/resampler.cpp';s=f.read_text(encoding='utf-8')
    s=checked_replace(s,'index - padding < request_.pitch_bend_length)', 'index - padding + 1 < request_.pitch_bend_length)')
    f.write_text(s,encoding='utf-8')
    f=src/'worldline/classic/classic_args.cpp';s=f.read_text(encoding='utf-8');f.write_text('#include <algorithm>\n'+s,encoding='utf-8')

def build(sdk,cache,target,tool,archive_cache=None):
    sdk=pathlib.Path(sdk).resolve();cache=pathlib.Path(cache);cache.mkdir(parents=True,exist_ok=True)
    archive_cache=cache if archive_cache is None else pathlib.Path(archive_cache)
    suffix='.exe' if os.name=='nt' else ''
    ndk=pathlib.Path(os.environ.get('ANDROID_NDK_HOME') or os.environ.get('ANDROID_NDK_ROOT') or sdk/'ndk/28.2.13676358').resolve()
    cmake=next((p for p in sorted((sdk/'cmake').glob('*/bin/cmake'+suffix),reverse=True) if p.is_file() and p.with_name('ninja'+suffix).is_file()),None)
    if cmake is None:
        c,n=shutil.which('cmake'),shutil.which('ninja')
        if not c or not n:raise ValueError('CMake/Ninja missing')
        cmake,ninja=pathlib.Path(c),pathlib.Path(n)
    else:ninja=cmake.with_name('ninja'+suffix)
    tc=ndk/'build/cmake/android.toolchain.cmake';git=shutil.which('git')
    if not git:raise ValueError('Git missing')
    for f in (cmake,ninja,tc,pathlib.Path(tool)):
        if not f.is_file():raise FileNotFoundError(f)
    with tempfile.TemporaryDirectory(prefix='mwl-',dir=cache) as td:
        w=pathlib.Path(td);src=w/'src';src.mkdir();common.run([git,'-C',src,'init','-q']);common.run([git,'-C',src,'-c','core.autocrlf=false','fetch','--depth=1','https://github.com/openutau/OpenUtau.git',COMMIT]);common.run([git,'-C',src,'-c','core.autocrlf=false','-c','core.longpaths=true','checkout','--detach','FETCH_HEAD'])
        if subprocess.check_output([git,'-C',str(src),'rev-parse','HEAD'],text=True).strip()!=COMMIT:raise ValueError('wrong legacy source commit')
        cpp=src/'cpp';header=(cpp/'worldline/worldline.h').read_text(encoding='utf-8')
        # Source-level pointer-returning ABI check before native build.
        if not re.search(r'\bWorldSynthesis\([^;]*double\s*\*\*\s*y\s*,',header,re.S) or 'F0FrameCount' in header or not re.search(r'\bResample\(const SynthRequest\* request, float\*\* y\)',header):raise ValueError('legacy header ABI mismatch')
        ws=(cpp/'WORKSPACE.bazel').read_text(encoding='utf-8');deps=w/'deps';deps.mkdir()
        for name,(url,prefix,integrity,patch) in common.DEPS.items():
            if not all(x in ws for x in (url,prefix,integrity)):raise ValueError('legacy dependency contract mismatch: '+name)
            arc=common.download(archive_cache,url,base64.b64decode(integrity).hex());common.extract(arc,prefix,deps/name)
            if patch:common.apply_pinned_patch(git,deps/name,subprocess.check_output([git,'-C',str(src),'show',f'{COMMIT}:cpp/third_party/{name}.patch']),common.PATCH_TARGETS[name])
        extract_absl(common.download(archive_cache,ABSL_URL,ABSL_SHA),deps)
        patch_source(cpp)
        b=w/'b';common.run([cmake,'-S',P/'MobileWorldlineFix12','-B',b,'-G','Ninja',f'-DCMAKE_MAKE_PROGRAM={ninja.as_posix()}',f'-DCMAKE_TOOLCHAIN_FILE={tc.as_posix()}','-DANDROID_ABI=arm64-v8a','-DANDROID_PLATFORM=android-26','-DANDROID_STL=c++_static','-DCMAKE_BUILD_TYPE=Release',f'-DOPENUTAU_CPP={cpp.as_posix()}',f'-DWORLDLINE_DEPS={deps.as_posix()}'])
        common.run([cmake,'--build',b,'--target','avs_mobwl','--parallel',str(min(8,max(1,int(os.environ.get("AVS_NATIVE_JOBS",os.cpu_count() or 2)))))]);lib=b/'libavs_mobwl.so'
        common.run([pathlib.Path(tool).with_name('llvm-strip'+suffix),'--strip-unneeded',lib]);digest=verify(tool,lib)
        target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(lib,target)
        notice=target.parent.parent/'NOTICE-MobileWorldline.txt'
        texts=['OpenUtau legacy source '+COMMIT+'\n', (src/'LICENSE.txt').read_text(encoding='utf-8',errors='replace')]
        for d in deps.iterdir():
            for f in sorted(d.iterdir()):
                if f.is_file() and f.name.lower().startswith(('license','copying','notice')):texts.append('\n'+d.name+'/'+f.name+'\n'+f.read_text(encoding='utf-8',errors='replace'))
        notice.write_text('\n'.join(texts),encoding='utf-8')
        return {'legacy_source_commit':COMMIT,'packaged_sha256':digest,'abi':'legacy mobile source rebuild','alignment':16384,'device_smoke':'NOT_RUN'}


def main():
    import argparse
    p=argparse.ArgumentParser();p.add_argument('--stage',type=pathlib.Path,required=True);p.add_argument('--sdk',type=pathlib.Path,required=True);p.add_argument('--readelf',type=pathlib.Path,required=True);a=p.parse_args()
    stage=a.stage.resolve();receipt_path=stage/'avs-mobile-receipt.json';receipt=json.loads(receipt_path.read_text(encoding='utf-8'))
    old=stage/'OpenUtauMobile/Platforms/Android/Lib/arm64-v8a/libworldline.so'
    original='374bcf24ddfe377f1fd250d56f6e258d46cdbc287386e2dbdd45434de966f9ba'
    if receipt.get('commit')!='70382fb81b4357df6d37a30d8d12e9684843fda6' or receipt.get('native_state')!='PENDING' or receipt.get('original_sha256')!=original or common.sha(old)!=original:raise ValueError('invalid pinned Mobile preparation receipt')
    result=build(a.sdk,stage.parent.parent/'Worldline-E10d2e',stage/'avs-native/arm64-v8a/libavs_mobwl.so',a.readelf)
    receipt.update(result,native_state='COMPLETE',mode='source-integrated; not runtime verified')
    tmp=receipt_path.with_suffix('.tmp');tmp.write_text(json.dumps(receipt,indent=2),encoding='utf-8');os.replace(tmp,receipt_path)
    print('[PASS] legacy Mobile Worldline source rebuild / ARM64 / 16 KiB / symbols; actual runtime NOT RUN',flush=True)
if __name__=='__main__':main()
