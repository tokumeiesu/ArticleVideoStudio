"""Build the actual pinned OpenUtau Worldline analysis/synthesis library.
No precompiled third-party binaries, no hand-supplied library, no silent fallback.
"""
import argparse, base64, hashlib, os, shutil, stat, subprocess, tempfile, urllib.request, zipfile, json, uuid
from pathlib import Path, PurePosixPath
COMMIT='6e44e042a2a00c6f356753ccc7cf278c601f15d1'
# Upstream cpp/WORKSPACE.bazel at COMMIT: exact archive hashes and patches.
DEPS={
 'libgvps':('https://github.com/Sleepwalking/libgvps/archive/2f1b4106d72f8f8138dc447bf0123820c0772cbd.zip','libgvps-2f1b4106d72f8f8138dc447bf0123820c0772cbd','6sxK57GyukEr6KZZEg937jfejQPlq2z5mQ4JnLU1H3w=',False),
 'libnpy':('https://github.com/llohse/libnpy/archive/refs/tags/v1.0.1.zip','libnpy-1.0.1','PJhkwb968IyI8gVkeKLG0lOWdGc7q5+bSgBCqEqFfxk=',False),
 'libpyin':('https://github.com/Sleepwalking/libpyin/archive/b38135390b335c3e8cea6ef35cf5093789b36dac.zip','libpyin-b38135390b335c3e8cea6ef35cf5093789b36dac','BRCmignOqiKCAiodLoTp031z6T4OdNjSiVai03D2Ugo=',True),
 'spline':('https://github.com/ttk592/spline/archive/5894beaf91e9adbfdbe5c6c9a1c60770e380e8e8.zip','spline-5894beaf91e9adbfdbe5c6c9a1c60770e380e8e8','DUK3fQ85jJrStykFh7YlxJw5ojN/bPqItqeTAgfZGjM=',True),
 'world':('https://github.com/mmorise/World/archive/f8dd5fb289db6a7f7f704497752bf32b258f9151.zip','World-f8dd5fb289db6a7f7f704497752bf32b258f9151','IFTxKolh7TkbCJxAHDkPmD9+9+MfY+q8sVoTVWMAHJU=',True),
}
HERE=Path(__file__).resolve().parent

def run(args,**kwargs):
    print('+', ' '.join(map(str,args)),flush=True)
    return subprocess.run(list(map(str,args)),check=True,**kwargs)

def sha(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()

def download(cache,url,digest):
    # 316: fixed digest archives may be retained across isolated builds.
    # Refuse links/junctions before reading or replacing a cache entry.
    cache=Path(os.path.abspath(cache))
    if not isinstance(digest,str) or len(digest)!=64 or any(c not in '0123456789abcdef' for c in digest):raise ValueError('invalid dependency digest')
    for p in (cache,*cache.parents):
        st=p.lstat()
        if not stat.S_ISDIR(st.st_mode) or getattr(st,'st_file_attributes',0)&0x400:raise ValueError('unsafe dependency cache directory')
    target=cache/(digest+'.zip')
    if target.exists() or target.is_symlink():
        st=target.lstat()
        if not stat.S_ISREG(st.st_mode) or getattr(st,'st_file_attributes',0)&0x400:raise ValueError('unsafe dependency cache entry')
        if 0<st.st_size<=128*1024*1024 and sha(target)==digest:return target
    with tempfile.NamedTemporaryFile(dir=cache,delete=False) as f:
        tmp=Path(f.name)
    try:
        with urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'AVS native build'}),timeout=120) as r,tmp.open('wb') as out:
            count=0
            while b:=r.read(1024*1024):
                count+=len(b)
                if count>128*1024*1024:raise ValueError('archive too large')
                out.write(b)
        if sha(tmp)!=digest:raise ValueError('upstream dependency SHA256 mismatch: '+url)
        os.replace(tmp,target);return target
    finally:tmp.unlink(missing_ok=True)

def extract(zpath,prefix,dst):
    dst.mkdir(parents=True,exist_ok=False);seen=set();size=0
    with zipfile.ZipFile(zpath) as z:
        if len(z.infolist())>30000:raise ValueError('archive entry count')
        for i in z.infolist():
            # ZipInfo.filename is normalized on Windows; validate the original
            # central-directory name before any path parsing or extraction.
            raw=i.orig_filename
            if raw!=i.filename or '\x00' in raw or '\\' in raw:raise ValueError('unsafe dependency archive entry')
            p=PurePosixPath(raw)
            if not p.parts or p.parts[0]!=prefix or p.is_absolute() or '..' in p.parts or '\\' in i.filename or any(':' in x for x in p.parts) or stat.S_ISLNK(i.external_attr>>16):raise ValueError('unsafe dependency archive entry')
            rel=p.parts[1:]
            if not rel:
                if not i.is_dir():raise ValueError('not a directory prefix')
                continue
            key='/'.join(rel).casefold()
            if key in seen:raise ValueError('duplicate archive entry')
            seen.add(key);size+=i.file_size
            if size>512*1024*1024:raise ValueError('archive expanded size')
            path=dst.joinpath(*rel)
            if i.is_dir():path.mkdir(parents=True,exist_ok=True)
            else:
                path.parent.mkdir(parents=True,exist_ok=True)
                with z.open(i) as src,path.open('xb') as out:shutil.copyfileobj(src,out)

# These are the complete target lists in the pinned OpenUtau patches.
PATCH_TARGETS = {'libpyin': ('common.h', 'pyin.c'),
                 'spline': ('src/spline.h',),
                 'world': ('src/d4c.cpp', 'src/synthesis.cpp', 'src/world/synthesis.h')}

def apply_pinned_patch(git, directory, patch_data, targets):
    """Try exact bytes, then LF-only normalization; never relax patch context."""
    directory=Path(directory).resolve()
    paths={name:directory/name for name in targets}
    for name,path in paths.items():
        if not path.is_file() or path.is_symlink() or not path.resolve().is_relative_to(directory):
            raise ValueError('missing or unsafe patch target: '+name)
    originals={name:path.read_bytes() for name,path in paths.items()}
    # Prevent a parent repository or global autocrlf/ignoreWhitespace settings
    # from changing the meaning of git apply. No commits or hooks are needed.
    run([git,'-C',directory,'init','-q','--template='])
    cmd=[str(git),'-C',str(directory),'-c','core.autocrlf=false',
         '-c','core.safecrlf=false','-c','apply.ignoreWhitespace=no',
         '-c','apply.whitespace=nowarn','apply','-p1','--whitespace=nowarn']
    def invoke(args, data):
        return subprocess.run(cmd+args+['-'],input=data,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    normalized_patch=patch_data.replace(b'\r\n',b'\n')
    stats=invoke(['--numstat','-z'],normalized_patch)
    if stats.returncode:
        raise ValueError('invalid pinned patch: '+stats.stderr.decode(errors='replace'))
    names=[]
    for record in stats.stdout.split(b'\0'):
        if not record:continue
        fields=record.split(b'\t',2)
        if len(fields)!=3 or not fields[2]:raise ValueError('unexpected patch target record')
        names.append(fields[2].decode('utf-8'))
    if sorted(names)!=sorted(targets):raise ValueError('unexpected pinned patch targets: '+repr(names))
    errors=[]
    try:
        for mode,data,inputs in (
            ('exact',patch_data,originals),
            ('LF-normalized',normalized_patch,{n:b.replace(b'\r\n',b'\n') for n,b in originals.items()}),
        ):
            for name,path in paths.items():path.write_bytes(inputs[name])
            check=invoke(['--check'],data)
            if check.returncode:
                errors.append(mode+': '+check.stderr.decode(errors='replace'))
                continue
            result=invoke([],data)
            if result.returncode:raise ValueError('patch apply failed: '+result.stderr.decode(errors='replace'))
            reverse=invoke(['--reverse','--check'],data)
            if reverse.returncode or any(path.read_bytes()==inputs[name] for name,path in paths.items()):
                raise ValueError('patch post-check failed: '+reverse.stderr.decode(errors='replace'))
            print('[PASS] pinned patch '+directory.name+' ('+mode+')',flush=True)
            return mode
        detail=', '.join(f'{name}: CRLF={b.count(bytes([13,10]))}, SHA256={hashlib.sha256(b).hexdigest()}' for name,b in originals.items())
        raise ValueError('pinned patch context mismatch; no patch skipped. '+detail+'\n'+'\n'.join(errors))
    except BaseException:
        for name,path in paths.items():path.write_bytes(originals[name])
        raise

def main():
    p=argparse.ArgumentParser();p.add_argument('--root',type=Path,required=True);p.add_argument('--sdk',type=Path,required=True);p.add_argument('--cache',type=Path,required=True);p.add_argument('--check-patches-only',action='store_true');a=p.parse_args()
    git=shutil.which('git') or str(Path(os.environ.get('ProgramFiles','C:/Program Files'))/'Git/cmd/git.exe')
    sdk=a.sdk.resolve();ndk=sdk/'ndk/28.2.13676358';tools=sdk/'cmake/3.22.1/bin';cmake=tools/'cmake.exe';ninja=tools/'ninja.exe';readelf=ndk/'toolchains/llvm/prebuilt/windows-x86_64/bin/llvm-readelf.exe';toolchain=ndk/'build/cmake/android.toolchain.cmake'
    for f in (cmake,ninja,readelf,toolchain):
        if not a.check_patches_only and not f.is_file():raise FileNotFoundError(f)
    a.cache.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='worldline-',dir=a.cache) as td:
        work=Path(td);src=work/'upstream';src.mkdir()
        run([git,'-C',src,'init','-q']);run([git,'-C',src,'-c','core.autocrlf=false','fetch','--depth=1','https://github.com/openutau/OpenUtau.git',COMMIT]);run([git,'-C',src,'-c','core.autocrlf=false','-c','core.longpaths=true','checkout','--detach','FETCH_HEAD'])
        actual=subprocess.check_output([git,'-C',str(src),'rev-parse','HEAD'],text=True).strip()
        if actual!=COMMIT:raise ValueError('wrong OpenUtau commit')
        cpp=src/'cpp';deps=work/'deps';deps.mkdir()
        for name,(url,prefix,integrity,patch) in DEPS.items():
            digest=base64.b64decode(integrity).hex();archive=download(a.cache,url,digest);extract(archive,prefix,deps/name)
            if patch:
                # Read the actual committed blob, independent of checkout CRLF conversion.
                patch_data=subprocess.check_output([git,'-C',str(src),'show',f'{COMMIT}:cpp/third_party/{name}.patch'])
                apply_pinned_patch(git,deps/name,patch_data,PATCH_TARGETS[name])
        if a.check_patches_only:
            print('WORLDLINE_PINNED_PATCHES_PASS (NDK build not run)',flush=True);return
        # Source build only. Explicitly omit audio output, tests and CLI (not used by AVS).
        b=work/'build';run([cmake,'-S',HERE/'WorldlineE10d2e','-B',b,'-G','Ninja',f'-DCMAKE_MAKE_PROGRAM={ninja.as_posix()}',f'-DCMAKE_TOOLCHAIN_FILE={toolchain.as_posix()}','-DANDROID_ABI=arm64-v8a','-DANDROID_PLATFORM=android-26','-DANDROID_STL=c++_static','-DCMAKE_BUILD_TYPE=Release',f'-DOPENUTAU_CPP={cpp.as_posix()}',f'-DWORLDLINE_DEPS={deps.as_posix()}'])
        run([cmake,'--build',b,'--parallel',str(min(8,max(1,int(os.environ.get("AVS_NATIVE_JOBS",os.cpu_count() or 2)))))]);lib=b/'libworldline.so';probe=b/'avs_worldline_smoke'
        strip=readelf.with_name('llvm-strip.exe');run([strip,'--strip-unneeded',lib]);digest=sha(lib);run([os.sys.executable,HERE/'Validate-Worldline-E10d2d.py',lib,readelf,digest]);
        if not probe.is_file():raise FileNotFoundError(probe)
        # Retain license texts alongside the native artifact. No voicebank bundled.
        license_paths=[('OpenUtau',src/'LICENSE.txt')]
        for name in DEPS:
            candidates=[x for x in (deps/name).iterdir() if x.is_file() and x.name.lower().startswith(('license','copying','notice','readme'))]
            license_paths.extend((name,x) for x in sorted(candidates))
        notice='OpenUtau Worldline source commit '+COMMIT+'\nSources and third-party notices:\n'
        for name,path in license_paths:notice+='\n===== '+name+'/'+path.name+' =====\n'+path.read_text(encoding='utf-8',errors='replace')+'\n'
        dest=a.root/'Adapters/Android/NativeWorldlineE10d2d';stage=work/'stage';(stage/'arm64-v8a').mkdir(parents=True)
        shutil.copy2(lib,stage/'arm64-v8a/libworldline.so');shutil.copy2(probe,stage/'avs_worldline_smoke');(stage/'NOTICE.txt').write_text(notice,encoding='utf-8');(stage/'build-report.json').write_text(json.dumps({'commit':COMMIT,'sha256':digest,'probe_sha256':sha(probe),'ndk':'28.2.13676358','static_abi':'PASS','device_smoke':'NOT_RUN'},indent=2),encoding='utf-8')
        # Same volume, but never inside the Android SDK recursive .so glob.
        backup_root=a.root/'.avs-native-build-backups'
        backup_root.mkdir(exist_ok=True)
        if backup_root.is_symlink() or getattr(backup_root.lstat(),'st_file_attributes',0)&getattr(stat,'FILE_ATTRIBUTE_REPARSE_POINT',0x400):raise ValueError('unsafe native backup directory')
        transaction=backup_root/('worldline-'+uuid.uuid4().hex);transaction.mkdir()
        staging=transaction/'new';shutil.copytree(stage,staging)
        backup=None
        if dest.exists():
            if dest.is_symlink() or getattr(dest.lstat(),'st_file_attributes',0)&getattr(stat,'FILE_ATTRIBUTE_REPARSE_POINT',0x400):raise ValueError('unsafe Worldline destination')
            backup=transaction/'previous';dest.rename(backup)
        try:staging.rename(dest)
        except BaseException:
            if backup is not None:backup.rename(dest)
            raise
        print('WORLDLINE_SOURCE_BUILD_PASS',digest,flush=True)
if __name__=='__main__':main()
