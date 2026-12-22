"""Build the Bionic crypto dependency from a fixed upstream source release.
Reuse the legacy bounded, hash-checked archive cache. No binary downloads.
Source pin: https://github.com/openssl/openssl/releases/expanded_assets/openssl-3.5.10
"""
import os, pathlib, shutil, subprocess, tarfile
VERSION='3.5.10'
PREFIX='openssl-'+VERSION
URL=f'https://github.com/openssl/openssl/releases/download/{PREFIX}/{PREFIX}.tar.gz'
SHA='809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03'
LIBS=('libcrypto.so','libssl.so')
NOTICE='LICENSE-OPENSSL.txt'

def extract(archive,destination):
    # Same strict archive policy as Foundation Worldline dependencies: one
    # known prefix, no links, no duplicate/case-colliding paths, bounded size.
    destination.mkdir(parents=True,exist_ok=False)
    seen=set();total=0
    with tarfile.open(archive,'r:gz') as t:
        for count,m in enumerate(t,1):
            raw=m.name;p=pathlib.PurePosixPath(raw);key=str(p).casefold()
            if count>60000 or not p.parts or p.parts[0]!=PREFIX or p.is_absolute() or '..' in p.parts or '\\' in raw or ':' in raw or key in seen or not (m.isfile() or m.isdir()):
                raise ValueError('Unsafe OpenSSL archive entry '+repr(raw))
            seen.add(key);total+=m.size
            if total>768*1024**2:raise ValueError('OpenSSL expanded size limit')
            path=destination.joinpath(*p.parts)
            if m.isdir():path.mkdir(parents=True,exist_ok=True)
            else:
                path.parent.mkdir(parents=True,exist_ok=True)
                with t.extractfile(m) as src,path.open('xb') as out:shutil.copyfileobj(src,out)
                path.chmod(0o755 if m.mode&0o111 else 0o644)
    return destination/PREFIX

def build(ndk,tool,work,stage,download,archive_cache=None):
    # The same NDK as the actual OpenUtau / Worldline candidate. Android's
    # OpenSSL configuration emits unversioned .so filenames for APK packing.
    work.mkdir(parents=True,exist_ok=False)
    cache=work/'archives' if archive_cache is None else archive_cache
    cache.mkdir(parents=True,exist_ok=True)
    archive=download(cache,URL,SHA)
    src=extract(archive,work/'source')
    perl=shutil.which('perl');make=shutil.which('make')
    if not perl or not make:raise RuntimeError('OpenSSL build requires perl and make')
    env=dict(os.environ,ANDROID_NDK_ROOT=str(ndk),PATH=str(tool.parent)+os.pathsep+os.environ.get('PATH',''))
    # Do not inherit host compiler/linker flags into the isolated cross-build.
    for k in ('CC','CXX','AR','RANLIB','CFLAGS','CXXFLAGS','CPPFLAGS','LDFLAGS','CROSS_COMPILE','CROSS_SYSROOT','ANDROID_NDK'):env.pop(k,None)
    log=work.parent.parent/'openutau320-openssl.log'
    with log.open('wb') as f:
        subprocess.run([perl,'Configure','android-arm64','shared','no-tests','no-legacy','-D__ANDROID_API__=29','-Wl,-z,max-page-size=16384'],cwd=src,env=env,stdout=f,stderr=subprocess.STDOUT,check=True,timeout=300)
        subprocess.run([make,'-j'+str(min(8,os.cpu_count() or 2)),'build_libs'],cwd=src,env=env,stdout=f,stderr=subprocess.STDOUT,check=True,timeout=3600)
    for name in LIBS:
        path=src/name
        if not path.is_file() or path.is_symlink():raise ValueError('Expected unversioned Android OpenSSL library: '+name)
        shutil.copy2(path,stage/name)
    shutil.copy2(src/'LICENSE.txt',stage/NOTICE)
