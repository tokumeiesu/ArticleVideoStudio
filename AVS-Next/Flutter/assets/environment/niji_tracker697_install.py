"""Pinned upstream desktop tracker build + non-camera model smoke test.
All native work occurs in child processes. No unverified SDK is published.
"""
import argparse, ctypes as c, hashlib, json, os, pathlib, platform, shutil, signal, stat, struct, subprocess, sys, tempfile, time, zipfile, zlib
from contextlib import contextmanager

SOURCE_SHA='4228120a67969008fc8c3cf2d1245f760407027a0bd6673402669cf238ad2050'
PREVIEW_SHA='f664ccc73693d7cd4a0ad3e2856c873874e59bb081308614b44f10d31aacdeb9'
MODEL_SHA='64184e229b263107bc2b804c6625db1341ff2bb731874b0bcc2fe6544e0bc9ff'
NAMES={'windows':('nijiexpose_embedded_tracker.dll','SDL3.dll'),'linux':('libnijiexpose_embedded_tracker.so','libSDL3.so.0'),'macos':('libnijiexpose_embedded_tracker.dylib','libSDL3.0.dylib')}

def sha(p):
    with open(p,'rb') as f:
        h=hashlib.sha256()
        for b in iter(lambda:f.read(1024*1024),b''):h.update(b)
        return h.hexdigest()

def say(s):print(s,flush=True)

@contextmanager
def lock(path):
    with open(path,'a+b') as f:
        f.seek(0);f.write(b'0');f.flush();f.seek(0)
        if os.name=='nt':
            import msvcrt
            msvcrt.locking(f.fileno(),msvcrt.LK_NBLCK,1)
        else:
            import fcntl
            fcntl.flock(f,fcntl.LOCK_EX|fcntl.LOCK_NB)
        try:yield
        finally:
            f.seek(0)
            if os.name=='nt':msvcrt.locking(f.fileno(),msvcrt.LK_UNLCK,1)
            else:fcntl.flock(f,fcntl.LOCK_UN)

def check_cancel(cancel):
    if cancel.exists():raise InterruptedError('Tracker setup cancelled')

def run(args,log,cancel,timeout=None):
    check_cancel(cancel)
    with log.open('ab') as out:
        out.write(('\n--- '+repr([str(x) for x in args])+'\n').encode());out.flush()
        p=subprocess.Popen([str(x) for x in args],stdout=out,stderr=subprocess.STDOUT,
            **({'creationflags':subprocess.CREATE_NEW_PROCESS_GROUP} if os.name=='nt' else {'start_new_session':True}))
        started=time.monotonic()
        try:
            while p.poll() is None:
                check_cancel(cancel)
                if timeout and time.monotonic()-started>timeout:raise TimeoutError('Tracker test timed out')
                time.sleep(.25)
            if p.returncode:raise RuntimeError(f'Command failed ({p.returncode}); see {log}')
        finally:
            if p.poll() is None:
                if os.name=='nt':subprocess.run(['taskkill','/PID',str(p.pid),'/T','/F'],stdout=out,stderr=out,check=False)
                else:
                    try:os.killpg(p.pid,signal.SIGKILL)
                    except ProcessLookupError:pass
                try:p.wait(timeout=15)
                except subprocess.TimeoutExpired:p.kill();p.wait()
    check_cancel(cancel)

def extract_source(bundle,dest):
    if sha(bundle)!=SOURCE_SHA:raise ValueError('Bundled source SHA-256 mismatch')
    with zipfile.ZipFile(bundle) as z:
        seen=set();total=0
        for i in z.infolist():
            p=pathlib.PurePosixPath(i.filename);total+=i.file_size
            if i.is_dir() or stat.S_ISLNK(i.external_attr>>16) or p.is_absolute() or any(x in ('','..','.') or ':' in x or '\\' in x for x in p.parts) or i.filename.casefold() in seen or total>32*1024*1024:raise ValueError('Invalid source archive')
            seen.add(i.filename.casefold())
        if dest.exists():
            actual={p.relative_to(dest).as_posix() for p in dest.rglob('*') if p.is_file() or p.is_symlink()}
            if actual!=set(z.namelist()):raise ValueError('Cached tracker source inventory mismatch; remove build cache only')
            for i in z.infolist():
                p=dest/i.filename
                if p.is_symlink() or p.read_bytes()!=z.read(i):raise ValueError('Cached tracker source modified: '+i.filename)
        else:
            with tempfile.TemporaryDirectory(dir=dest.parent) as t:
                candidate=pathlib.Path(t)/'source';candidate.mkdir()
                for i in z.infolist():
                    p=candidate/i.filename;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(z.read(i))
                candidate.rename(dest)
    return dest

def patch_preview699(source, dest, header, controls=False):
    # Keep the upstream archive and its verified extraction unchanged. The
    # patched source has its own cache and runtime directory.
    if sha(header)!=PREVIEW_SHA:raise ValueError('Preview header SHA-256 mismatch')
    text=(source/'native/tracker/embedded.cpp').read_text(encoding='utf-8')
    def change(old,new):
        nonlocal text
        if text.count(old)!=1:raise ValueError('Preview patch anchor mismatch: '+old[:60])
        text=text.replace(old,new,1)
    change('#include "embedded.h"','#include "embedded.h"\n#include "avs_preview699.hpp"')
    change('bool flip=false,show=false,json=false;','bool flip=false,show=false,json=false,avs_preview=false;')
    change('std::optional<niji::PreviewFrame> preview;};','std::optional<niji::PreviewFrame> preview;std::optional<avs699::Image> avs_preview;};')
    change('bool active=true;','bool active=true;\n  avs699::Image avs_latest;')
    change('int64_t last_ts = -1;','int64_t last_ts = -1;\n      auto last_preview=Clock::time_point::min();')
    change('        stream.publish(std::move(packet));', '        if(o.avs_preview && !stream.stopped() && (last_preview==Clock::time_point::min() || Clock::now()-last_preview>=std::chrono::milliseconds(100))) {\n          const uint8_t* pixels=nullptr;char* error=nullptr;\n          auto status=MpImageDataUint8(image,&pixels,&error);check(status,error,"read AVS preview pixels");\n          avs699::Image p;\n          if(p.capture(pixels,MpImageGetWidth(image),MpImageGetHeight(image),MpImageGetChannels(image))) {\n            if(result.value.face_landmarks_count) {\n              const auto& l=result.value.face_landmarks[0];\n              for(const auto& edge:niji::face_connections)if(edge[0]<l.landmarks_count&&edge[1]<l.landmarks_count){\n                const auto& a=l.landmarks[edge[0]];const auto& b=l.landmarks[edge[1]];p.line(a.x,a.y,b.x,b.y);\n              }\n              for(unsigned i=0;i<l.landmarks_count&&i<478;++i)p.dot(l.landmarks[i].x,l.landmarks[i].y);\n            }\n            packet.avs_preview=std::move(p);last_preview=Clock::now();\n          }\n        }\n        stream.publish(std::move(packet));')
    change('extern "C" NT_API void* nt_start(const NtConfig* c,char* error,int size) noexcept {','static void* start_impl699(const NtConfig* c,char* error,int size,bool avs_preview) noexcept {')
    change('o.flip=c->flip!=0;o.show=c->preview!=0;','o.avs_preview=avs_preview;o.flip=c->flip!=0;o.show=!avs_preview&&c->preview!=0;')
    change('extern "C" NT_API int nt_poll(', 'extern "C" NT_API void* nt_start(const NtConfig* c,char* error,int size) noexcept {return start_impl699(c,error,size,false);}\nextern "C" NT_API void* nt_start_preview699(const NtConfig* c,char* error,int size) noexcept {return start_impl699(c,error,size,true);}\nextern "C" NT_API int nt_preview699(void* value,uint8_t* dst,int capacity,int* w,int* h) noexcept {\n  if(!value)return -1;\n  try{return static_cast<Session*>(value)->avs_latest.take(dst,capacity,w,h);}catch(...){return -1;}\n}\nextern "C" NT_API int nt_poll(')
    change('if(result)*result=frame.tracking;','if(result)*result=frame.tracking;\n      if(frame.avs_preview)s.avs_latest=std::move(*frame.avs_preview);')
    change('s.inference->join();s.active=false;return 0;','s.inference->join();s.avs_latest={};s.active=false;return 0;')
    if controls:
        # Compose the selected layers on the consumer thread, not the inference
        # thread. The raw video is never sent when its display bit is off.
        change('std::optional<avs699::Image> avs_preview;};','std::optional<avs699::Image> avs_preview,avs_wire;};')
        change('avs699::Image avs_latest;','avs699::Image avs_latest,avs_wire_latest;')
        change('            if(result.value.face_landmarks_count) {','            avs699::Image wire=p;\n            for(size_t i=0;i<wire.rgba.size();i+=4)wire.rgba[i]=wire.rgba[i+1]=wire.rgba[i+2]=0;\n            if(result.value.face_landmarks_count) {')
        change('p.line(a.x,a.y,b.x,b.y);','wire.line(a.x,a.y,b.x,b.y);')
        change('p.dot(l.landmarks[i].x,l.landmarks[i].y);','wire.dot(l.landmarks[i].x,l.landmarks[i].y);')
        change('packet.avs_preview=std::move(p);','packet.avs_wire=std::move(wire);packet.avs_preview=std::move(p);')
        change('if(frame.avs_preview)s.avs_latest=std::move(*frame.avs_preview);','if(frame.avs_preview&&frame.avs_wire){s.avs_latest=std::move(*frame.avs_preview);s.avs_wire_latest=std::move(*frame.avs_wire);}')
        change('s.avs_latest={};s.active=false;','s.avs_latest={};s.avs_wire_latest={};s.active=false;')
        old=text[text.index('extern "C" NT_API int nt_preview699('):text.index('extern "C" NT_API int nt_poll(')]
        change(old,'''extern "C" NT_API int nt_preview700(void* value,uint8_t* dst,int capacity,int* w,int* h,int flags) noexcept {
  if(!value||flags<0||flags>3)return -1;
  try{
    auto& s=*static_cast<Session*>(value);auto& raw=s.avs_latest;auto& wire=s.avs_wire_latest;
    if(raw.rgba.empty())return 0;
    if(!dst||!w||!h||capacity<0||size_t(capacity)<raw.rgba.size()||raw.rgba.size()!=wire.rgba.size()||raw.width!=wire.width||raw.height!=wire.height)return -1;
    for(size_t i=0;i<raw.rgba.size();i+=4){
      const bool overlay=(flags&2)&&(wire.rgba[i]||wire.rgba[i+1]||wire.rgba[i+2]);
      for(int k=0;k<3;++k)dst[i+k]=overlay?wire.rgba[i+k]:(flags&1)?raw.rgba[i+k]:0;
      dst[i+3]=255;
    }
    *w=raw.width;*h=raw.height;const int n=int(raw.rgba.size());raw.rgba.clear();wire.rgba.clear();return n;
  }catch(...){return -1;}
}
extern "C" NT_API int nt_preview699(void* value,uint8_t* dst,int capacity,int* w,int* h) noexcept {
  return nt_preview700(value,dst,capacity,w,h,3);
}
''')
    expected=text.encode('utf-8')
    rel='native/tracker/embedded.cpp';extra='native/tracker/avs_preview699.hpp'
    if dest.exists():
        actual={p.relative_to(dest).as_posix() for p in dest.rglob('*') if p.is_file() or p.is_symlink()}
        originals={p.relative_to(source).as_posix() for p in source.rglob('*') if p.is_file()}
        if actual!=originals|{extra}:raise ValueError('Preview source inventory mismatch')
        for name in actual:
            target=dest/name;wanted=expected if name==rel else header.read_bytes() if name==extra else (source/name).read_bytes()
            if target.is_symlink() or target.read_bytes()!=wanted:raise ValueError('Preview source cache modified: '+name)
    else:
        with tempfile.TemporaryDirectory(dir=dest.parent) as td:
            candidate=pathlib.Path(td)/'source';shutil.copytree(source,candidate)
            (candidate/rel).write_bytes(expected);shutil.copyfile(header,candidate/extra);candidate.rename(dest)
    return dest

class Blend(c.Structure):_fields_=[('name',c.c_char*128),('value',c.c_float)]
class Frame(c.Structure):_fields_=[('timestamp',c.c_int64),('face',c.c_int),('count',c.c_int),('position',c.c_float*3),('q',c.c_float*4),('blends',Blend*64)]
class Config(c.Structure):_fields_=[('model',c.c_char_p),('device',c.c_int),('flip',c.c_int),('preview',c.c_int),('width',c.c_int),('height',c.c_int),('fps',c.c_double),('image',c.c_char_p),('output',c.c_char_p),('overlay',c.c_char_p),('repeat',c.c_int),('key_callback',c.c_void_p),('key_context',c.c_void_p)]

def blank_png(path):
    def chunk(tag,data):return struct.pack('>I',len(data))+tag+data+struct.pack('>I',zlib.crc32(tag+data)&0xffffffff)
    w=h=256;path.write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress((b'\x00'+bytes([127])*w*3)*h))+chunk(b'IEND',b''))

def probe(root,osname,preview=False,controls=False):
    preview=preview or controls
    # A synthetic no-face image tests model initialization and a real inference
    # frame without opening the user's camera, requesting permission or saving data.
    if (c.sizeof(Config),c.sizeof(Frame),c.sizeof(Blend))!=(88,8496,132):raise ValueError('ABI size mismatch')
    tracker,sdl=(root/n for n in NAMES[osname]);model=root/'face_landmarker.task'
    if sha(model)!=MODEL_SHA:raise ValueError('Face model SHA-256 mismatch')
    dll_directory=os.add_dll_directory(str(root)) if os.name=='nt' else None
    try:
        keep=c.CDLL(str(sdl),mode=c.RTLD_GLOBAL);lib=c.CDLL(str(tracker))
        for symbol in ('nt_start','nt_poll','nt_stop','nt_event','nt_devices'):getattr(lib,symbol)
        lib.nt_start.argtypes=[c.POINTER(Config),c.c_char_p,c.c_int];lib.nt_start.restype=c.c_void_p
        lib.nt_poll.argtypes=[c.c_void_p,c.POINTER(Frame),c.c_char_p,c.c_int];lib.nt_poll.restype=c.c_int
        lib.nt_stop.argtypes=[c.c_void_p];lib.nt_stop.restype=None
        start=lib.nt_start
        if preview:
            start=lib.nt_start_preview699;start.argtypes=lib.nt_start.argtypes;start.restype=c.c_void_p
            read_preview=lib.nt_preview699;read_preview.argtypes=[c.c_void_p,c.POINTER(c.c_uint8),c.c_int,c.POINTER(c.c_int),c.POINTER(c.c_int)];read_preview.restype=c.c_int
        if controls:
            select=lib.nt_preview700;select.argtypes=[c.c_void_p,c.POINTER(c.c_uint8),c.c_int,c.POINTER(c.c_int),c.POINTER(c.c_int),c.c_int];select.restype=c.c_int
        with tempfile.TemporaryDirectory(prefix='avs-niji-probe-') as td:
            image=pathlib.Path(td)/'blank.png';blank_png(image)
            cfg=Config();cfg.model=str(model).encode();cfg.image=str(image).encode();cfg.width=640;cfg.height=480;cfg.fps=30;cfg.repeat=1
            for flags in (range(4) if controls else [3]):
                err=c.create_string_buffer(4096);frame=Frame();h=start(c.byref(cfg),err,len(err))
                if not h:raise RuntimeError('nt_start: '+err.value.decode(errors='replace'))
                try:
                    end=time.monotonic()+90;seen=False
                    while time.monotonic()<end:
                        code=lib.nt_poll(h,c.byref(frame),err,len(err))
                        if code==2:
                            if frame.face!=0 or frame.count!=0:raise RuntimeError('Unexpected synthetic image face result')
                            if preview:
                                pixels=(c.c_uint8*(320*240*4))();w=c.c_int();hgt=c.c_int()
                                n=select(h,pixels,len(pixels),c.byref(w),c.byref(hgt),flags) if controls else read_preview(h,pixels,len(pixels),c.byref(w),c.byref(hgt))
                                if not (0<w.value<=320 and 0<hgt.value<=240 and n==w.value*hgt.value*4 and bytes(pixels[:n])==bytes([127,127,127,255] if flags&1 else [0,0,0,255])*(w.value*hgt.value)):raise RuntimeError('Preview RGBA probe failed')
                                if read_preview(h,pixels,len(pixels),c.byref(w),c.byref(hgt))!=0:raise RuntimeError('Preview frame was not consumed')
                            seen=True
                        elif code==0:
                            if not seen:raise RuntimeError('No inference frame returned')
                            say('PASS: non-camera image inference and stream completion');break
                        elif code!=1:raise RuntimeError('nt_poll: '+err.value.decode(errors='replace'))
                        time.sleep(.01)
                    else:raise TimeoutError('No tracker frame before timeout')
                finally:lib.nt_stop(h)
    finally:
        if dll_directory:dll_directory.close()

def validate_record(dest,osname,preview=False,controls=False):
    rec=json.loads((dest/'stage.json').read_text())
    if rec.get('schema')!=(4 if controls else 3 if preview else 2) or rec.get('platform')!=osname or rec.get('sourceSha256')!=SOURCE_SHA:raise ValueError('Existing SDK not from this recipe; keep it and use the original tracker, or remove it after stopping AVS')
    if preview and rec.get('previewSha256')!=PREVIEW_SHA:raise ValueError('Preview SDK recipe mismatch')
    if controls and rec.get('controlsRecipe')!='preview-layers-700':raise ValueError('Preview controls SDK recipe mismatch')
    for name in (*NAMES[osname],'face_landmarker.task'):
        if sha(dest/name)!=rec['files'][name]:raise ValueError('SDK checksum mismatch: '+name)
    if sha(dest/'face_landmarker.task')!=MODEL_SHA:raise ValueError('Model checksum mismatch')

# Only the explicitly approved one-tap Linux setup may invoke a package
# manager. Fixed package names, no shell, no third-party repository changes.
LINUX_TOOLS701={'ninja':'ninja-build','clang':'clang','clang++':'clang','git':'git','jq':'jq','curl':'curl','tar':'tar','pkg-config':'pkg-config','javac':'default-jdk','bash':'bash','cc':'build-essential','c++':'build-essential'}

def linux_missing701(cmake,which=shutil.which,exists_pkg=None):
    if exists_pkg is None:
        def exists_pkg(name):
            exe=which('pkg-config')
            return bool(exe and subprocess.run([exe,'--exists',name],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=15).returncode==0)
    result=[]
    if not cmake and not which('cmake'):result.append('cmake')
    for tool,pkg in LINUX_TOOLS701.items():
        if not which(tool):result.append(pkg)
    for module,pkg in [('x11','libx11-dev'),('xtst','libxtst-dev')]:
        if not exists_pkg(module):result.append(pkg)
    return list(dict.fromkeys(result))

def linux_plan701(packages,release,*,root,exists=pathlib.Path.exists):
    allowed={'cmake','libx11-dev','libxtst-dev',*LINUX_TOOLS701.values()}
    if not packages or any(p not in allowed for p in packages):raise ValueError('Invalid prerequisite package list')
    ids={}
    for line in release.splitlines():
        key,sep,value=line.partition('=')
        if sep and key in ('ID','ID_LIKE'):ids[key]=value.strip().strip('\"').strip("'")
    if not set((ids.get('ID','')+' '+ids.get('ID_LIKE','')).lower().split())&{'debian','ubuntu'}:raise RuntimeError('Automatic tracker dependencies: Debian/Ubuntu family only')
    apt=pathlib.Path('/usr/bin/apt-get');pk=pathlib.Path('/usr/bin/pkexec')
    if not exists(apt) or (not root and not exists(pk)):raise RuntimeError('apt-get / administrator approval (pkexec) unavailable')
    prefix=[] if root else [str(pk)]
    return [prefix+[str(apt),'update'],prefix+[str(apt),'install','-y',*packages]]

def linux_prepare701(cmake,log,cancel):
    packages=linux_missing701(cmake)
    if not packages:return
    say('不足するLinux開発環境: '+', '.join(packages))
    plan=linux_plan701(packages,pathlib.Path('/etc/os-release').read_text(),root=os.geteuid()==0)
    for args in plan:
        check_cancel(cancel)
        # Do not kill an elevated package manager mid-transaction. A cancel
        # request takes effect before the next command or SDK build.
        say('管理者承認が必要な場合は許可してください。パッケージ処理中の中断は処理完了後に反映します。')
        with log.open('ab') as out:
            out.write(('\n--- '+repr(args)+'\n').encode());out.flush()
            subprocess.run(args,stdout=out,stderr=subprocess.STDOUT,check=True)
        check_cancel(cancel)
    remaining=linux_missing701(cmake)
    if remaining:raise RuntimeError('Linux dependencies still missing: '+', '.join(remaining))

def host_supported702(osname, machine, sys_platform, bits):
    if bits!=64:return False
    if osname=='macos':return sys_platform=='darwin' and machine.lower() in ('arm64','aarch64')
    return machine.lower() in ('x86_64','amd64','x64') and ((osname=='windows' and sys_platform=='win32') or (osname=='linux' and sys_platform.startswith('linux')))

def patch_macos702(source,dest):
    """Adapt only the AVS standalone host; retain upstream pinned Apple SDK recipe."""
    host=source/'CMakeLists.txt';text=host.read_text(encoding='utf-8')
    old='if(NOT WIN32 AND NOT CMAKE_SYSTEM_NAME STREQUAL "Linux")\n    message(FATAL_ERROR "AVS tracker build supports Windows/Linux x64")\nendif()\nif(NOT CMAKE_SIZEOF_VOID_P EQUAL 8 OR NOT CMAKE_SYSTEM_PROCESSOR MATCHES "^(x86_64|amd64|AMD64)$")\n    message(FATAL_ERROR "AVS tracker build supports x64 only")\nendif()'
    if text.count(old)!=1:raise ValueError('macOS host patch anchor mismatch')
    text=text.replace(old,'''if(NOT APPLE OR NOT CMAKE_SYSTEM_NAME STREQUAL "Darwin" OR NOT CMAKE_SIZEOF_VOID_P EQUAL 8 OR NOT CMAKE_HOST_SYSTEM_PROCESSOR STREQUAL "arm64" OR NOT CMAKE_OSX_ARCHITECTURES STREQUAL "arm64")
    message(FATAL_ERROR "AVS macOS tracker requires native Apple Silicon")
endif()
set(SDL_FRAMEWORK OFF CACHE BOOL "" FORCE)
set(CMAKE_INSTALL_NAME_DIR "@loader_path")
set(CMAKE_BUILD_WITH_INSTALL_RPATH ON)
set(CMAKE_INSTALL_RPATH "@loader_path")
add_link_options("LINKER:-headerpad_max_install_names")''',1)
    expected=text.encode('utf-8')
    files={q.relative_to(source).as_posix():q for q in source.rglob('*') if q.is_file()}
    if dest.exists():
        actual={q.relative_to(dest).as_posix():q for q in dest.rglob('*') if q.is_file() or q.is_symlink()}
        if set(actual)!=set(files):raise ValueError('macOS source inventory mismatch')
        for name,q in actual.items():
            if q.is_symlink() or q.read_bytes()!=(expected if name=='CMakeLists.txt' else files[name].read_bytes()):raise ValueError('macOS source cache modified: '+name)
    else:
        with tempfile.TemporaryDirectory(dir=dest.parent) as tmp:
            candidate=pathlib.Path(tmp)/'source';shutil.copytree(source,candidate)
            (candidate/'CMakeLists.txt').write_bytes(expected);candidate.rename(dest)
    return dest

def macos_env702(cmake):
    # Flutter launched from Finder often lacks Homebrew on PATH. The pinned
    # upstream recipe uses the same native Apple Silicon Homebrew location.
    os.environ['PATH']='/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin'+os.pathsep+os.environ.get('PATH','')
    for tool in ('xcrun','otool','lipo','install_name_tool','codesign'):
        if not shutil.which(tool):raise RuntimeError('macOS build tool missing: '+tool)
    jdk=os.environ.get('JAVA_HOME','')
    if not jdk or not (pathlib.Path(jdk)/'bin/javac').is_file():
        result=subprocess.run(['/usr/libexec/java_home'],capture_output=True,text=True,timeout=15)
        jdk=result.stdout.strip() if result.returncode==0 else ''
        if not jdk or not (pathlib.Path(jdk)/'bin/javac').is_file():jdk='/opt/homebrew/opt/openjdk/libexec/openjdk.jdk/Contents/Home'
    if not (pathlib.Path(jdk)/'bin/javac').is_file():raise RuntimeError('Apple Silicon JDK required (Homebrew openjdk or JAVA_HOME)')
    os.environ['JAVA_HOME']=jdk;os.environ['PATH']=str(pathlib.Path(jdk)/'bin')+os.pathsep+os.environ['PATH']
    return cmake or shutil.which('cmake')

def macos_relocate702(candidate,tracker,sdl,log,cancel):
    # SDL's linked install name is read from the actual build artifact, not guessed.
    # Relocate before the probe; test only the same files that are published.
    def inspect(args):return subprocess.check_output(args,text=True,timeout=15).splitlines()
    old=inspect(['otool','-D',str(sdl)])
    if len(old)!=2 or not old[1].strip():raise ValueError('SDL dylib install name missing')
    old=old[1].strip();t,d=(candidate/n for n in NAMES['macos'])
    links=[line.strip().split(' (compatibility version',1)[0] for line in inspect(['otool','-L',str(t)])[1:]]
    if links.count(old)!=1:raise ValueError('Tracker SDL dependency mismatch: '+old)
    for f in (d,t):
        if subprocess.check_output(['lipo','-archs',str(f)],text=True,timeout=15).strip()!='arm64':raise ValueError('Native arm64 dylib required: '+f.name)
    run(['install_name_tool','-id','@loader_path/'+d.name,str(d)],log,cancel)
    run(['install_name_tool','-id','@loader_path/'+t.name,*(['-change',old,'@loader_path/'+d.name] if old!='@loader_path/'+d.name else []),str(t)],log,cancel)
    for f in (d,t):
        deps=[line.strip().split(' (compatibility version',1)[0] for line in inspect(['otool','-L',str(f)])[1:]]
        allowed={'@loader_path/'+d.name,'@loader_path/'+t.name}
        if not deps or '@loader_path/'+f.name not in deps or (f==t and '@loader_path/'+d.name not in deps) or any(dep not in allowed and not dep.startswith(('/System/Library/','/usr/lib/')) for dep in deps):raise ValueError('Unexpected non-portable dylib dependency: '+repr(deps))
    # Editing Mach-O invalidates its old signature. Ad-hoc sign local artifacts,
    # never alter AVS app entitlements or bypass host library validation.
    for f in (d,t):
        run(['codesign','--force','--sign','-',str(f)],log,cancel)
        run(['codesign','--verify','--strict',str(f)],log,cancel)

def install(data,bundle,osname,cmake,cancel,preview=False,controls=False,install_linux_deps=False):
    preview=preview or controls
    if not host_supported702(osname,platform.machine(),sys.platform,c.sizeof(c.c_void_p)*8):raise ValueError('Native Windows/Linux x64 or macOS arm64 host required')
    if osname=='macos' and not controls:raise ValueError('macOS requires current preview controls SDK')
    root=data/'NijiTracker';root.mkdir(parents=True,exist_ok=True);dest=root/(osname+('-preview700' if controls else '-preview699' if preview else ''))
    work=root/(('build700-' if controls else 'build699-' if preview else 'build697-')+osname);work.mkdir(exist_ok=True);log=work/'install.log'
    say('ログ: '+str(log))
    with lock(root/'install.lock'):
        check_cancel(cancel)
        if dest.exists():
            say('既存SDKのSHA-256・画像推論を再検査')
            validate_record(dest,osname,preview,controls)
            run([sys.executable,'-I','-S','-B',__file__,'--probe',dest,'--platform',osname,*(['--preview'] if preview else []),*(['--controls'] if controls else [])],log,cancel,360 if controls else 120)
            say('PASS: existing SDK verified');return
        source=extract_source(bundle,work/'source');build=work/'b'
        if preview:source=patch_preview699(source,work/('source-preview700' if controls else 'source-preview699'),pathlib.Path(__file__).with_name('niji_preview699.hpp'),controls)
        if osname=='linux' and install_linux_deps:linux_prepare701(cmake,log,cancel)
        if osname=='macos':
            source=patch_macos702(source,work/'source-macos702')
            cmake=macos_env702(cmake)
        cmake=cmake or shutil.which('cmake')
        if not cmake:raise RuntimeError('CMake 3.24+ required; see log and install build prerequisites')
        missing=[x for x in (('pwsh','git') if osname=='windows' else ('ninja','clang','clang++','git','jq','curl','tar','pkg-config','javac','bash')) if not shutil.which(x)]
        if missing:raise RuntimeError('Build tools missing: '+', '.join(missing))
        say('固定版SDL3 / nijitrack SDKの構成（依存取得あり）')
        run([cmake,'-S',source,'-B',build,*(['-G','Visual Studio 17 2022','-A','x64'] if osname=='windows' else ['-G','Ninja','-DCMAKE_BUILD_TYPE=Release']),*(['-DCMAKE_OSX_ARCHITECTURES=arm64','-DCMAKE_OSX_DEPLOYMENT_TARGET='+subprocess.check_output(['xcrun','--sdk','macosx','--show-sdk-version'],text=True,timeout=15).strip()] if osname=='macos' else [])],log,cancel)
        say('MediaPipe / Halide / Embedded tracker のビルド')
        run([cmake,'--build',build,'--config','Release','--target','nijiexpose_embedded_tracker'],log,cancel)
        artifact=(build/'avs-artifacts-Release.txt').read_text(encoding='utf-8').splitlines()
        if len(artifact)!=4:raise ValueError('CMake artifact inventory invalid')
        tracker,sdl,sdl_license,sdk=map(pathlib.Path,artifact)
        for path in (tracker,sdl,sdl_license,sdk):
            if not path.resolve().is_relative_to(build.resolve()):raise ValueError('Artifact outside managed build tree: '+str(path))
        with tempfile.TemporaryDirectory(dir=root) as t:
            candidate=pathlib.Path(t)/osname;candidate.mkdir();lic=candidate/'licenses';lic.mkdir()
            for f,n in zip((tracker,sdl),NAMES[osname]):shutil.copyfile(f,candidate/n)
            if osname=='macos':macos_relocate702(candidate,tracker,sdl,log,cancel)
            modeldir=source/'vendor/nijitrack/models';shutil.copyfile(modeldir/'face_landmarker.task',candidate/'face_landmarker.task')
            if sha(candidate/'face_landmarker.task')!=MODEL_SHA:raise ValueError('Face model SHA-256 mismatch')
            for f,n in ((source/'LICENSE','LICENSE.nijiexpose'),(source/'native/tracker/LICENSE.nijitrack','LICENSE.nijitrack'),(modeldir/'LICENSE.apache-2.0','LICENSE.model'),(sdl_license,'LICENSE.SDL3'),(sdk/'LICENSE.mediapipe','LICENSE.mediapipe'),(sdk/'LICENSE.halide','LICENSE.halide'),(sdk/'SOURCE.txt','SOURCE.sdk.txt')):shutil.copyfile(f,lic/n)
            shutil.copytree(sdk/'licenses',lic/'dependencies')
            say('カメラ非使用・固定モデルの画像推論検査')
            run([sys.executable,'-I','-S','-B',__file__,'--probe',candidate,'--platform',osname,*(['--preview'] if preview else []),*(['--controls'] if controls else [])],log,cancel,360 if controls else 120)
            files={n:sha(candidate/n) for n in (*NAMES[osname],'face_landmarker.task')}
            (candidate/'stage.json').write_text(json.dumps({'schema':4 if controls else 3 if preview else 2,**({'controlsRecipe':'preview-layers-700'} if controls else {}),**({'previewSha256':PREVIEW_SHA} if preview else {}),'platform':osname,'sourceSha256':SOURCE_SHA,'modelSha256':MODEL_SHA,'files':files,'proof':'synthetic-image-inference-no-camera'},indent=2)+'\n')
            validate_record(candidate,osname,preview,controls);check_cancel(cancel)
            if dest.exists():raise FileExistsError('Existing SDK preserved')
            candidate.rename(dest)
        say('PASS: SDK published; actual camera remains untested')

if __name__=='__main__':
    a=argparse.ArgumentParser(description=__doc__);a.add_argument('--platform',required=True,choices=NAMES);a.add_argument('--probe',type=pathlib.Path);a.add_argument('--data-root',type=pathlib.Path);a.add_argument('--source',type=pathlib.Path);a.add_argument('--cmake');a.add_argument('--cancel',type=pathlib.Path);a.add_argument('--preview',action='store_true');a.add_argument('--controls',action='store_true');a.add_argument('--install-linux-deps',action='store_true')
    n=a.parse_args();n.preview=n.preview or n.controls
    try:
        if n.probe:probe(n.probe,n.platform,n.preview,n.controls)
        else:
            if not all((n.data_root,n.source,n.cancel)):a.error('data root, source and cancel path required')
            install(n.data_root,n.source,n.platform,n.cmake,n.cancel,n.preview,n.controls,n.install_linux_deps)
    except Exception as e:print('ERROR: '+str(e),file=sys.stderr,flush=True);sys.exit(1)
