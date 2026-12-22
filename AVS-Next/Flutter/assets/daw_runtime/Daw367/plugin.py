"""Isolated desktop offline native plug-in processor. Explicitly trusted plug-ins only.
CLAP ABI 1.x, stereo audio effect, one input/output port, no sidechains; Windows / Linux X11 / macOS Cocoa floating editor when supported.
VST3 uses Pedalboard. Input/output PCM WAV, 48 kHz, max 180 s.
"""
import ctypes as c, wave, sys, pathlib, math, struct, plistlib, json, os, tempfile
from contextlib import contextmanager
from ctypes import c_void_p as P, c_char_p as S, c_uint32 as U, c_int32 as I, c_int64 as L, c_bool as B, c_double as D, c_float as F, c_uint64 as Q
FN=c.CFUNCTYPE
class Version(c.Structure): _fields_=[('major',U),('minor',U),('revision',U)]
class Entry(c.Structure): _fields_=[('version',Version),('init',FN(B,S)),('deinit',FN(None)),('factory',FN(P,S))]
class Desc(c.Structure): _fields_=[('version',Version),('id',S),('name',S)]
class Factory(c.Structure): _fields_=[('count',FN(U,P)),('descriptor',FN(c.POINTER(Desc),P,U)),('create',FN(P,P,P,S))]
class Host(c.Structure): _fields_=[('version',Version),('data',P),('name',S),('vendor',S),('url',S),('host_version',S),('extension',FN(P,P,S)),('restart',FN(None,P)),('process',FN(None,P)),('callback',FN(None,P))]
class Plugin(c.Structure): _fields_=[('desc',P),('data',P),('init',FN(B,P)),('destroy',FN(None,P)),('activate',FN(B,P,D,U,U)),('deactivate',FN(None,P)),('start',FN(B,P)),('stop',FN(None,P)),('reset',FN(None,P)),('process',FN(I,P,P)),('extension',FN(P,P,S)),('main',FN(None,P))]
class Port(c.Structure): _fields_=[('id',U),('name',c.c_char*256),('flags',U),('channels',U),('type',S),('inplace',U)]
class Ports(c.Structure): _fields_=[('count',FN(U,P,B)),('get',FN(B,P,U,B,c.POINTER(Port)))]
class NotePort(c.Structure): _fields_=[("id",U),("supported",U),("preferred",U),("name",c.c_char*256)]
class NotePorts(c.Structure): _fields_=[("count",FN(U,P,B)),("get",FN(B,P,U,B,c.POINTER(NotePort)))]
class EventHeader(c.Structure): _fields_=[("size",U),("time",U),("space",c.c_uint16),("type",c.c_uint16),("flags",U)]
class NoteEvent(c.Structure): _fields_=[("header",EventHeader),("note_id",I),("port",c.c_int16),("channel",c.c_int16),("key",c.c_int16),("velocity",D)]
class ParamInfo(c.Structure): _fields_=[('id',U),('flags',U),('cookie',P),('name',c.c_char*256),('module',c.c_char*1024),('minimum',D),('maximum',D),('default',D)]
STATE_LIMIT390=1024*1024
class StateOut390(c.Structure): _fields_=[('ctx',P),('write',FN(L,P,P,Q))]
class StateIn390(c.Structure): _fields_=[('ctx',P),('read',FN(L,P,P,Q))]
class State390(c.Structure): _fields_=[('save',FN(B,P,c.POINTER(StateOut390))),('load',FN(B,P,c.POINTER(StateIn390)))]
def state_save390(state,pointer):
    result=bytearray();failed=[False]
    def write(stream,buf,n):
        if n>STATE_LIMIT390-len(result) or (n and not buf):failed[0]=True;return -1
        if n:result.extend(c.string_at(buf,n))
        return n
    stream=StateOut390(None,FN(L,P,P,Q)(write))
    if not state.save(pointer,c.byref(stream)) or failed[0] or not result:raise ValueError('CLAP state save failed or exceeds 1 MiB')
    return bytes(result)
def state_load390(state,pointer,data):
    if not 0<len(data)<=STATE_LIMIT390:raise ValueError('CLAP state size')
    pos=0;failed=False
    def read(stream,buf,n):
        nonlocal pos,failed
        count=min(n,len(data)-pos)
        if count and not buf:failed=True;return -1
        if count:c.memmove(buf,data[pos:pos+count],count);pos+=count
        return count
    stream=StateIn390(None,FN(L,P,P,Q)(read))
    if not state.load(pointer,c.byref(stream)) or failed or pos!=len(data):raise ValueError('CLAP state load failed')
class HostThreadCheck407(c.Structure): _fields_=[('is_main_thread',FN(B,P)),('is_audio_thread',FN(B,P))]
class ThreadRole407:
    def __init__(self):
        import threading
        self.owner=threading.get_ident();self.threading=threading;self.local=threading.local()
        self.extension=HostThreadCheck407(FN(B,P)(lambda p:self.threading.get_ident()==self.owner),FN(B,P)(lambda p:bool(getattr(self.local,'audio',False))))
    def audio_call(self,fn,*args):
        previous=getattr(self.local,'audio',False);self.local.audio=True
        try:return fn(*args)
        finally:self.local.audio=previous
class HostLatency405(c.Structure): _fields_=[('changed',FN(None,P))]
# CLAP parameter flags: HIDDEN=4, READONLY=8, AUTOMATABLE=32. BYPASS=16 is valid.
def automatable405(flags):return bool(flags&32) and not flags&12
class Latency388(c.Structure): _fields_=[("get",FN(U,P))]
class Params(c.Structure): _fields_=[('count',FN(U,P)),('info',FN(B,P,U,c.POINTER(ParamInfo))),('value',FN(B,P,U,c.POINTER(D)))]
class ParamEvent(c.Structure): _fields_=[('header',EventHeader),('id',U),('cookie',P),('note_id',I),('port',c.c_int16),('channel',c.c_int16),('key',c.c_int16),('value',D)]
class MidiEvent(c.Structure): _fields_=[("header",EventHeader),("port",c.c_uint16),("data",c.c_uint8*3)]
class Buffer(c.Structure): _fields_=[('data32',c.POINTER(c.POINTER(F))),('data64',P),('channels',U),('latency',U),('constant',Q)]
class InEvents(c.Structure): _fields_=[('ctx',P),('size',FN(U,P)),('get',FN(P,P,U))]
class OutEvents(c.Structure): _fields_=[('ctx',P),('push',FN(B,P,P))]
class Process(c.Structure): _fields_=[('steady',L),('frames',U),('transport',P),('inputs',c.POINTER(Buffer)),('outputs',c.POINTER(Buffer)),('in_count',U),('out_count',U),('events',c.POINTER(InEvents)),('out_events',c.POINTER(OutEvents))]
# CLAP 1.x floating editor; Linux X11 uses host timer and POSIX fd dispatch.
class Gui384(c.Structure):
    _fields_=[('supported',FN(B,P,S,B)),('preferred',P),('create',FN(B,P,S,B)),('destroy',FN(None,P)),('scale',P),('size',P),('can_resize',P),('hints',P),('adjust',P),('set_size',P),('parent',P),('transient',P),('title',FN(None,P,S)),('show',FN(B,P)),('hide',FN(B,P))]
class HostGui384(c.Structure):
    _fields_=[('hints',FN(None,P)),('resize',FN(B,P,U,U)),('show',FN(B,P)),('hide',FN(B,P)),('closed',FN(None,P,B))]
class HostParams384(c.Structure):
    _fields_=[('rescan',FN(None,P,U)),('clear',FN(None,P,U,U)),('request_flush',FN(None,P))]
class ParamsFlush384(c.Structure):
    _fields_=Params._fields_+[('value_to_text',P),('text_to_value',P),('flush',FN(None,P,c.POINTER(InEvents),c.POINTER(OutEvents)))]
class HostTimer406(c.Structure):
    _fields_=[('register',FN(B,P,U,c.POINTER(U))),('unregister',FN(B,P,U))]
class PluginTimer406(c.Structure):
    _fields_=[('on_timer',FN(None,P,U))]
class HostFd406(c.Structure):
    _fields_=[('register',FN(B,P,I,U)),('modify',FN(B,P,I,U)),('unregister',FN(B,P,I))]
class PluginFd406(c.Structure):
    _fields_=[('on_fd',FN(None,P,I,U))]

def editor_api406():
    if sys.platform=='win32':return b'win32'
    if sys.platform=='darwin':return b'cocoa'
    if sys.platform.startswith('linux') and os.environ.get('DISPLAY'):return b'x11'
    return None

class LinuxEditorLoop406:
    # CLAP timer/posix-fd callbacks are invoked only by the session owner.
    # Bounded registrations and non-blocking poll avoid stalling the PCM pipe.
    def __init__(self):
        import time,select
        self.time=time;self.select=select;self.timers={};self.fds={};self.next_id=1
        self.timer=HostTimer406(FN(B,P,U,c.POINTER(U))(self.register_timer),FN(B,P,U)(self.unregister_timer))
        self.fd=HostFd406(FN(B,P,I,U)(self.register_fd),FN(B,P,I,U)(self.modify_fd),FN(B,P,I)(self.unregister_fd))
    def register_timer(self,p,ms,out):
        if not out or not 1<=ms<=86400000 or len(self.timers)>=256 or self.next_id>=0xffffffff:return False
        ident=self.next_id;self.next_id+=1;period=max(ms,5)/1000;self.timers[ident]=(period,self.time.monotonic()+period);out[0]=ident;return True
    def unregister_timer(self,p,ident):return self.timers.pop(ident,None) is not None
    def valid_fd(self,fd,flags):
        if fd<0 or not 1<=flags<=7:return False
        try:os.fstat(fd);return True
        except OSError:return False
    def register_fd(self,p,fd,flags):
        if fd in self.fds or len(self.fds)>=256 or not self.valid_fd(fd,flags):return False
        self.fds[fd]=flags;return True
    def modify_fd(self,p,fd,flags):
        if fd not in self.fds or not self.valid_fd(fd,flags):return False
        self.fds[fd]=flags;return True
    def unregister_fd(self,p,fd):return self.fds.pop(fd,None) is not None
    def pump(self,plugin,pointer):
        now=self.time.monotonic();ext=plugin.extension(pointer,b'clap.timer-support') if self.timers else None
        if ext:
            cb=c.cast(ext,c.POINTER(PluginTimer406)).contents.on_timer
            for ident,(period,due) in list(self.timers.items()):
                if due<=now and self.timers.get(ident)==(period,due):
                    self.timers[ident]=(period,now+period);cb(pointer,ident)
        ext=plugin.extension(pointer,b'clap.posix-fd-support') if self.fds else None
        if ext:
            sel=self.select;poll=sel.poll();snapshot=dict(self.fds)
            for fd,flags in snapshot.items():
                poll.register(fd,(sel.POLLIN if flags&1 else 0)|(sel.POLLOUT if flags&2 else 0)|(sel.POLLPRI if flags&4 else 0))
            cb=c.cast(ext,c.POINTER(PluginFd406)).contents.on_fd
            for fd,mask in poll.poll(0):
                if fd not in self.fds or self.fds[fd]!=snapshot.get(fd):continue
                flags=self.fds[fd];events=((1 if mask&sel.POLLIN else 0)|(2 if mask&sel.POLLOUT else 0)|(4 if mask&(sel.POLLERR|sel.POLLHUP|sel.POLLNVAL|sel.POLLPRI) else 0))
                if events:cb(pointer,fd,events)
                if mask&sel.POLLNVAL:self.fds.pop(fd,None)

class EditorHost384:
    def __init__(self):
        self.closed=False;self.destroyed=False;self.flush=False;self.show_requested=False
        self.api=editor_api406();self.linux=LinuxEditorLoop406() if self.api in (b'win32',b'x11',b'cocoa') else None
        self.gui=HostGui384(FN(None,P)(lambda p:None),FN(B,P,U,U)(lambda p,w,h:False),FN(B,P)(self.show),FN(B,P)(self.hide),FN(None,P,B)(self.close))
        self.params=HostParams384(FN(None,P,U)(lambda p,f:None),FN(None,P,U,U)(lambda p,i,f:None),FN(None,P)(lambda p:setattr(self,'flush',True)))
    def show(self,p):self.show_requested=True;return True
    def hide(self,p):self.closed=True;return True
    def close(self,p,destroyed):self.closed=True;self.destroyed=destroyed
    def extension(self,p,name):
        if name==b'clap.gui':return c.addressof(self.gui)
        if name==b'clap.params':return c.addressof(self.params)
        if self.linux and name==b'clap.timer-support':return c.addressof(self.linux.timer)
        if self.api==b'x11' and self.linux and name==b'clap.posix-fd-support':return c.addressof(self.linux.fd)
        return None

def win32_pump384(idle_sleep=True):
    if sys.platform!='win32':raise RuntimeError('CLAP floating editor currently requires Windows')
    from ctypes import wintypes as wt
    import time
    user=c.WinDLL('user32',use_last_error=True);msg=wt.MSG()
    peek=user.PeekMessageW;peek.argtypes=[c.POINTER(wt.MSG),wt.HWND,U,U,U];peek.restype=wt.BOOL
    trans=user.TranslateMessage;trans.argtypes=[c.POINTER(wt.MSG)];trans.restype=wt.BOOL
    dispatch=user.DispatchMessageW;dispatch.argtypes=[c.POINTER(wt.MSG)];dispatch.restype=c.c_ssize_t
    def pump():
        for _ in range(256):
            if not peek(c.byref(msg),None,0,0,1):break
            if msg.message==0x12:raise RuntimeError('CLAP editor message loop terminated')
            trans(c.byref(msg));dispatch(c.byref(msg))
        if idle_sleep:time.sleep(.005)
    return pump

_cocoa_started407=False
def cocoa_pump407(idle_sleep=True):
    global _cocoa_started407
    # The worker owns NSApplication on its main thread. Typed objc_msgSend calls
    # are required on arm64; do not use a variadic ctypes signature.
    import threading,time
    if sys.platform!='darwin' or threading.current_thread() is not threading.main_thread():
        raise RuntimeError('Cocoa editor requires macOS main thread')
    appkit=c.CDLL('/System/Library/Frameworks/AppKit.framework/AppKit')
    objc=c.CDLL('/usr/lib/libobjc.A.dylib')
    objc.objc_getClass.argtypes=[S];objc.objc_getClass.restype=P
    objc.sel_registerName.argtypes=[S];objc.sel_registerName.restype=P
    def method(restype,*args):return FN(restype,P,P,*args)(('objc_msgSend',objc))
    obj=method(P);void=method(None);one=method(None,P);policy=method(B,c.c_long)
    next_event=method(P,c.c_ulong,P,P,B);run_mode=method(B,P,P)
    selector=objc.sel_registerName;cls=objc.objc_getClass
    pool_cls=cls(b'NSAutoreleasePool');app_cls=cls(b'NSApplication');date_cls=cls(b'NSDate');loop_cls=cls(b'NSRunLoop')
    foundation=c.CDLL('/System/Library/Frameworks/Foundation.framework/Foundation')
    mode=P.in_dll(foundation,'NSDefaultRunLoopMode').value
    if not all((pool_cls,app_cls,date_cls,loop_cls,mode)):raise RuntimeError('Cocoa runtime unavailable')
    pool=obj(pool_cls,selector(b'new'))
    try:
        app=obj(app_cls,selector(b'sharedApplication'))
        if not app:raise RuntimeError('NSApplication unavailable')
        # Accessory app: independent plug-in windows, without a second Dock icon.
        if not _cocoa_started407:
            if not policy(app,selector(b'setActivationPolicy:'),1):raise RuntimeError('Cocoa activation policy unavailable')
            void(app,selector(b'finishLaunching'));_cocoa_started407=True
    finally:void(pool,selector(b'drain'))
    def pump():
        pool=obj(pool_cls,selector(b'new'))
        try:
            past=obj(date_cls,selector(b'distantPast'))
            # Bounded polling, no nested modal run loop and no wait for input.
            for _ in range(64):
                ev=next_event(app,selector(b'nextEventMatchingMask:untilDate:inMode:dequeue:'),c.c_ulong(-1).value,past,mode,True)
                if not ev:break
                one(app,selector(b'sendEvent:'),ev)
            loop=obj(loop_cls,selector(b'currentRunLoop'))
            run_mode(loop,selector(b'runMode:beforeDate:'),mode,past)
            void(app,selector(b'updateWindows'))
        finally:void(pool,selector(b'drain'))
        if idle_sleep:time.sleep(.005)
    return pump

def editor_pump407(api,host,plugin,pointer,idle_sleep):
    if api==b'win32':platform_pump=win32_pump384() if idle_sleep else win32_pump384(False)
    elif api==b'cocoa':platform_pump=cocoa_pump407(False)
    elif api==b'x11':platform_pump=lambda:None
    else:raise RuntimeError('CLAP floating display API unavailable')
    def pump():
        platform_pump()
        if host.linux:host.linux.pump(plugin,pointer)
        if idle_sleep and api!=b'win32':
            import time
            time.sleep(.005)
    return pump

def clap_editor384(plugin,pointer,host,requested,pump=None):
    import time
    api=editor_api406()
    if api is None:raise RuntimeError('CLAP floating GUI requires Win32, Cocoa or Linux X11 DISPLAY')
    if pump is None:pump=editor_pump407(api,host,plugin,pointer,True)
    ext=plugin.extension(pointer,b'clap.gui')
    if not ext:raise RuntimeError('CLAP has no native editor')
    gui=c.cast(ext,c.POINTER(Gui384)).contents
    if not gui.supported(pointer,api,True):raise RuntimeError('CLAP does not support floating editor for this display API')
    if not gui.create(pointer,api,True):raise RuntimeError('CLAP GUI creation failed')
    ext=plugin.extension(pointer,b'clap.params');params=c.cast(ext,c.POINTER(ParamsFlush384)).contents if ext else None
    empty=InEvents(None,FN(U,P)(lambda p:0),FN(P,P,U)(lambda p,i:None));out=OutEvents(None,FN(B,P,P)(lambda p,e:True))
    def flush():
        if host.flush and params and params.flush:host.flush=False;params.flush(pointer,c.byref(empty),c.byref(out))
    try:
        if gui.title:gui.title(pointer,b'ArticleVideo Studio - CLAP')
        host.show_requested=False
        if not gui.show(pointer):raise RuntimeError('CLAP GUI show failed')
        end=time.monotonic()+19*60
        while not host.closed:
            if time.monotonic()>end:raise TimeoutError('CLAP editor timed out')
            pump()
            if requested[0]:requested[0]=False;plugin.main(pointer)
            flush()
            if host.show_requested and not host.closed:host.show_requested=False;gui.show(pointer)
        flush()
    finally:
        # Even a plugin-side window destruction requires host acknowledgement.
        if not host.destroyed:gui.hide(pointer)
        gui.destroy(pointer)

class LiveEditor405:
    """Owner-thread, nonblocking floating CLAP editor. A pipe reader only reads bytes."""
    def __init__(self,plugin,pointer,host,requested,roles):
        self.roles=roles;self.plugin=plugin;self.pointer=pointer;self.host=host;self.requested=requested;self.gui=None;self.message_pump=None
        self.empty=InEvents(None,FN(U,P)(lambda p:0),FN(P,P,U)(lambda p,i:None));self.out=OutEvents(None,FN(B,P,P)(lambda p,e:True))
    def open(self):
        if self.gui is not None:return True
        ext=self.plugin.extension(self.pointer,b'clap.gui')
        if not ext:return False
        gui=c.cast(ext,c.POINTER(Gui384)).contents
        api=editor_api406()
        if api is None or not gui.supported(self.pointer,api,True):return False
        pump=editor_pump407(api,self.host,self.plugin,self.pointer,False)
        self.host.closed=False;self.host.destroyed=False;self.host.show_requested=False
        if not gui.create(self.pointer,api,True):return False
        self.gui=gui;self.message_pump=pump
        try:
            if gui.title:gui.title(self.pointer,b'ArticleVideo Studio - CLAP (Live)')
            if not gui.show(self.pointer):self.close();return False
            self.pump();return True
        except BaseException:self.close();raise
    def pump(self):
        if self.gui is None:
            if self.host.linux:self.host.linux.pump(self.plugin,self.pointer)
            if self.requested[0]:self.requested[0]=False;self.plugin.main(self.pointer)
            return
        # The owner also serializes process/flush, so flush cannot race a PCM block.
        self.message_pump()
        if self.requested[0]:self.requested[0]=False;self.plugin.main(self.pointer)
        if self.host.flush:
            self.host.flush=False;ext=self.plugin.extension(self.pointer,b'clap.params')
            if ext:
                params=c.cast(ext,c.POINTER(ParamsFlush384)).contents
                if params.flush:self.roles.audio_call(params.flush,self.pointer,c.byref(self.empty),c.byref(self.out))
        if self.host.closed:self.close()
        elif self.host.show_requested:self.host.show_requested=False;self.gui.show(self.pointer)
    def close(self):
        gui=self.gui;self.gui=None;self.message_pump=None
        if gui is not None:
            try:
                if not self.host.destroyed:gui.hide(self.pointer)
            finally:gui.destroy(self.pointer)

def read_exact421(stream,size,allow_eof=False):
    # Pipe read boundaries are not message boundaries. Never accept a partial packet.
    if size<0 or size>STATE_LIMIT390:raise ValueError('Live packet size')
    data=bytearray()
    while len(data)<size:
        chunk=stream.read(size-len(data))
        if not chunk:
            if not data and allow_eof:return b''
            raise ValueError('Truncated live packet')
        data.extend(chunk)
    return bytes(data)

def write_all421(stream,data):
    view=memoryview(data)
    while view:
        n=stream.write(view)
        if not isinstance(n,int) or n<=0 or n>len(view):raise OSError('Incomplete live response')
        view=view[n:]

def live_messages405(stream,block,instrument):
    # Bounded reader: native editor/main callbacks stay on the session owner thread.
    import queue,threading
    inbox=queue.Queue(1)
    def reader():
        try:
            while True:
                raw=read_exact421(stream,4,True)
                if not raw:inbox.put(None);return
                if len(raw)!=4:raise ValueError('Truncated live header')
                n=struct.unpack('<I',raw)[0]
                if n in (0xffffffff,0xfffffffe,0xfffffffd):size=0
                elif n>(4608 if instrument else 128):raise ValueError('Live event limit')
                else:size=n*4 if instrument else 2048+16*n
                data=read_exact421(stream,size)
                if len(data)!=size:raise ValueError('Truncated live block')
                inbox.put((n,data))
        except Exception as exc:inbox.put(exc)
    threading.Thread(target=reader,daemon=True,name='AVS CLAP pipe reader').start()
    while True:
        # No artificial sleep in the audio request path. GUI pump runs only when idle.
        try:item=inbox.get(timeout=.005)
        except queue.Empty:block.pump_gui405();continue
        if item is None:return
        if isinstance(item,Exception):raise item
        yield item


def clap_binary(path):
    path=pathlib.Path(path).resolve(strict=True)
    if path.is_file(): return path
    if not path.is_dir() or path.suffix.lower()!='.clap': raise ValueError('Invalid CLAP path')
    with (path/'Contents'/'Info.plist').open('rb') as f: info=plistlib.load(f)
    name=info.get('CFBundleExecutable')
    if not isinstance(name,str) or not name or name in ('.','..') or '/' in name or '\\' in name: raise ValueError('Invalid CLAP bundle executable')
    binary=(path/'Contents'/'MacOS'/name).resolve(strict=True)
    if not binary.is_relative_to(path) or not binary.is_file(): raise ValueError('Invalid CLAP bundle binary')
    return binary
@contextmanager
def clap_session(path, plugin_id='', instrument=False, parameter_info=None, editor=False, saved_state390=None, live_gui405=False):
    import numpy as np
    lib=c.CDLL(str(clap_binary(path)));entry=Entry.in_dll(lib,'clap_entry')
    if entry.version.major!=1 or not entry.init(str(path).encode()): raise RuntimeError('CLAP entry initialization failed')
    pointer=None;plugin=None;active=False;started=False
    noop=FN(None,P)(lambda p:None); requested=[False];restart=[False];latency_changed=[False]
    callback=FN(None,P)(lambda p:requested.__setitem__(0,True));restart_cb=FN(None,P)(lambda p:restart.__setitem__(0,True))
    latency_host=HostLatency405(FN(None,P)(lambda p:latency_changed.__setitem__(0,True)))
    roles=ThreadRole407()
    editor_host=EditorHost384() if editor or live_gui405 else None
    def host_extension(p,name):
        if name==b'clap.latency':return c.addressof(latency_host)
        if name==b'clap.thread-check':return c.addressof(roles.extension)
        return editor_host.extension(p,name) if editor_host else None
    extension=FN(P,P,S)(host_extension)
    host=Host(Version(1,2,0),None,b'ArticleVideo Studio',b'AVS',b'https://example.invalid',b'0.1',extension,restart_cb,noop,callback)
    live_editor=None
    try:
        fp=entry.factory(b'clap.plugin-factory');
        if not fp: raise RuntimeError('CLAP factory absent')
        factory=c.cast(fp,c.POINTER(Factory)).contents;count=factory.count(fp)
        if not 1<=count<=512: raise RuntimeError('Invalid CLAP plug-in count')
        descriptors=[factory.descriptor(fp,i).contents for i in range(count)]
        matches=[d for d in descriptors if not plugin_id or d.id.decode()==plugin_id]
        if len(matches)!=1: raise RuntimeError('Select explicit CLAP id: '+', '.join(d.id.decode() for d in descriptors))
        pointer=factory.create(fp,c.byref(host),matches[0].id)
        if not pointer: raise RuntimeError('CLAP create failed')
        plugin=c.cast(pointer,c.POINTER(Plugin)).contents
        if not plugin.init(pointer): raise RuntimeError('CLAP init failed')
        sx=plugin.extension(pointer,b'clap.state');state=c.cast(sx,c.POINTER(State390)).contents if sx else None
        if saved_state390 is not None:
            if state is None:raise ValueError('CLAP state extension unavailable')
            state_load390(state,pointer,saved_state390)
        ext=plugin.extension(pointer,b'clap.audio-ports')
        if not ext: raise RuntimeError('CLAP audio ports absent')
        ports=c.cast(ext,c.POINTER(Ports)).contents
        for is_input in (True,False):
            if is_input and instrument:
                if ports.count(pointer,True)!=0: raise RuntimeError("Instrument must have no audio input")
                continue
            p=Port()
            if ports.count(pointer,is_input)!=1 or not ports.get(pointer,0,is_input,c.byref(p)) or p.channels!=2: raise RuntimeError('Requires exactly one stereo input and output')
        dialect=0
        if instrument:
            ne=plugin.extension(pointer,b'clap.note-ports')
            if not ne: raise RuntimeError('CLAP note ports absent')
            nports=c.cast(ne,c.POINTER(NotePorts)).contents; npinfo=NotePort()
            if nports.count(pointer,True)!=1 or not nports.get(pointer,0,True,c.byref(npinfo)):raise RuntimeError('One note input required')
            dialect=1 if npinfo.supported&1 else 2 if npinfo.supported&2 else 0
            if not dialect:raise RuntimeError('CLAP or MIDI 1.0 note dialect required')
        parameters={}
        if parameter_info is not None:
            ext=plugin.extension(pointer,b'clap.params')
            if ext:
                params=c.cast(ext,c.POINTER(Params)).contents
                count=params.count(pointer)
                if count>4096:raise ValueError('CLAP parameter limit')
                for i in range(count):
                    info=ParamInfo();value=D()
                    if not params.info(pointer,i,c.byref(info)):raise ValueError('CLAP parameter info failure')
                    if not params.value(pointer,info.id,c.byref(value)):continue
                    if info.id in parameters or info.id==0xffffffff or not all(math.isfinite(x) for x in (info.minimum,info.maximum,info.default,value.value)) or not info.minimum<=info.default<=info.maximum or not info.minimum<=value.value<=info.maximum:raise ValueError('Invalid CLAP parameter metadata')
                    parameters[info.id]=info
                    if automatable405(info.flags):
                        parameter_info.append(dict(id=info.id,name=info.name.decode('utf-8','replace'),module=info.module.decode('utf-8','replace'),minimum=info.minimum,maximum=info.maximum,value=value.value,stepped=bool(info.flags&1)))
        if editor:clap_editor384(plugin,pointer,editor_host,requested)
        active=plugin.activate(pointer,48000,1,512)
        if not active: raise RuntimeError('CLAP activate failed')
        started=roles.audio_call(plugin.start,pointer)
        if not started: raise RuntimeError('CLAP start failed')
        empty=InEvents(None,FN(U,P)(lambda p:0),FN(P,P,U)(lambda p,i:None));out_events=OutEvents(None,FN(B,P,P)(lambda p,e:False))
        steady=0
        # Reuse native callback closures across blocks. Event structs stay alive only
        # during process(); never expose a previous block's events after it returns.
        events=[]
        event_list=InEvents(None,FN(U,P)(lambda p:len(events)),FN(P,P,U)(lambda p,i:c.addressof(events[i]) if i<len(events) else None))
        process_fn=plugin.process
        restart[0]=False;latency_changed[0]=False
        if live_gui405:live_editor=LiveEditor405(plugin,pointer,editor_host,requested,roles)
        def block(pcm, notes=(), automation=()):
            nonlocal steady
            if restart[0] or latency_changed[0]:raise RuntimeError('CLAP configuration changed; reconnect before PDC')
            n=pcm.shape[1]
            if pcm.shape[0]!=2 or not 1<=n<=512:raise ValueError('Stereo block 1..512 required')
            inp=np.ascontiguousarray(pcm,dtype=np.float32);out=np.zeros((2,n),dtype=np.float32)
            ptrs=lambda arr:(c.POINTER(F)*2)(*(arr[i].ctypes.data_as(c.POINTER(F)) for i in range(2)))
            ip,op=ptrs(inp),ptrs(out);ib,ob=Buffer(ip,None,2,0,0),Buffer(op,None,2,0,0)
            events.clear()
            for offset,on,ch,key,velocity in notes:
                if not instrument or not 0<=offset<n: raise ValueError('Invalid note event')
                if dialect==1:events.append(NoteEvent(EventHeader(c.sizeof(NoteEvent),offset,0,0 if on else 1,0),-1,0,ch,key,velocity/127))
                else:events.append(MidiEvent(EventHeader(c.sizeof(MidiEvent),offset,0,10,0),0,(c.c_uint8*3)((0x90 if on else 0x80)|ch,key,velocity if on else 0)))
            for offset,param_id,value in automation:
                info=parameters.get(param_id)
                if info is None or not automatable405(info.flags) or not 0<=offset<n or not math.isfinite(value) or not info.minimum<=value<=info.maximum or (info.flags&1 and value!=int(value)):raise ValueError('Invalid or non-automatable CLAP parameter')
                events.append(ParamEvent(EventHeader(c.sizeof(ParamEvent),offset,0,5,0),param_id,None,-1,-1,-1,-1,value))
            events.sort(key=lambda e:e.header.time)
            process=Process(steady,n,None,None if instrument else c.pointer(ib),c.pointer(ob),0 if instrument else 1,1,c.pointer(event_list if events else empty),c.pointer(out_events))
            try:rc=roles.audio_call(process_fn,pointer,c.byref(process))
            finally:events.clear()
            if rc not in (1,2,3,4): raise RuntimeError('CLAP process error')
            steady+=n
            if requested[0]:requested[0]=False;plugin.main(pointer)
            if restart[0] or latency_changed[0]:raise RuntimeError('CLAP configuration changed; reconnect before PDC')
            return out
        latency_ext=plugin.extension(pointer,b'clap.latency')
        block.latency388=int(c.cast(latency_ext,c.POINTER(Latency388)).contents.get(pointer)) if latency_ext else 0
        if not 0<=block.latency388<=48000:raise ValueError('Unsupported CLAP latency')
        block.latency_check389=lambda: not restart[0] and not latency_changed[0] and (not latency_ext or int(c.cast(latency_ext,c.POINTER(Latency388)).contents.get(pointer))==block.latency388)
        def reset412():
            if not plugin.reset or not block.latency_check389():return False
            roles.audio_call(plugin.reset,pointer)
            # CLAP steady_time is monotonic across transport discontinuities.
            return block.latency_check389()
        block.reset412=reset412
        block.save_state390=(lambda:state_save390(state,pointer)) if state else None
        if live_editor is not None:
            block.open_gui405=live_editor.open
            block.pump_gui405=live_editor.pump
        yield block
    finally:
        if live_editor is not None:live_editor.close()
        if plugin and pointer:
            if started:roles.audio_call(plugin.stop,pointer)
            if active:plugin.deactivate(pointer)
            plugin.destroy(pointer)
        entry.deinit()
def clap_process(path, pcm, plugin_id='', editor=False):
    import numpy as np
    with clap_session(path,plugin_id,editor=editor) as block:
        return np.concatenate([block(pcm[:,i:i+512]) for i in range(0,pcm.shape[1],512)],axis=1)

@contextmanager
def live_effect(path,name=''):
    if path.suffix.lower()=='.clap':
        with clap_session(path,name) as block:yield block
    elif path.suffix.lower()=='.vst3':
        from pedalboard import load_plugin
        plug=load_plugin(str(path),plugin_name=name or None)
        if not plug.is_effect:raise ValueError('Only stereo effect plugins supported in this live path')
        def block(pcm):return plug.process(pcm,48000,buffer_size=256,reset=False)
        yield block
    else:raise ValueError('VST3 or CLAP required')

def live_main(path,name):
    # Preserve binary stdout exclusively for the host protocol, including native plugin prints.
    import os, numpy as np
    output=os.fdopen(os.dup(sys.stdout.fileno()),'wb',buffering=0)
    os.dup2(sys.stderr.fileno(),sys.stdout.fileno())
    with output,live_effect(path,name) as block:
        output.write(b'AVS369OK')
        while True:
            raw=sys.stdin.buffer.read(2048)
            if not raw:return
            if len(raw)!=2048:raise ValueError('Truncated audio block')
            pcm=np.frombuffer(raw,dtype='<f4').reshape(256,2).T.copy()
            result=np.asarray(block(pcm),dtype=np.float32)
            if result.shape!=pcm.shape or not np.isfinite(result).all():raise ValueError('Plugin requires unsupported buffering or returned invalid PCM')
            output.write(np.clip(result.T,-1,1).astype('<f4').tobytes())

def vst_latency_guard410(plug,block):
    # Pedalboard compensates its reported latency itself. Keep the effective IPC
    # latency unknown; a reported change is a reason to reconnect, not double PDC.
    def reported():
        value=getattr(plug,'reported_latency_samples',None)
        if value is None:return None
        value=int(value)
        if not 0<=value<=48000:raise ValueError('VST3 reported latency limit')
        return value
    # The first successful PCM block establishes the baseline after Pedalboard
    # has prepared the plugin. Before that, reported latency may be provisional.
    initial=[]
    def stable():
        value=reported()
        if not initial:initial.append(value)
        return value==initial[0]
    block.latency388=-1
    block.latency_check389=stable
    def reset412():
        reset=getattr(plug,'reset',None)
        if not callable(reset):return False
        reset() # Pedalboard clears DSP history, preserving parameter values.
        return True # existing post-process latency guard still applies
    block.reset412=reset412

# Both offline streams may return a burst of previously withheld PCM. Account
# for all submitted frames (including bounded zero-input drain), before trimming
# the final block to the requested duration. Never accept invented surplus PCM.
class VstOfflineDebt420:
    LIMIT=48000
    def __init__(self):self.pending=0
    def accept(self,pcm,submitted):
        import numpy as np
        if pcm.ndim!=2 or pcm.shape[0]!=2 or not np.isfinite(pcm).all():raise ValueError('Invalid VST3 streaming PCM')
        available=self.pending+submitted
        if pcm.shape[1]>available:raise ValueError('VST3 surplus PCM beyond submitted input')
        self.pending=available-pcm.shape[1]
        if self.pending>self.LIMIT:raise ValueError('VST3 latency drain budget exceeded')
        return pcm

def vst_buffer_budget414(path,latency_header):
    if path.suffix.lower()!='.vst3' or not latency_header:return 0
    text=os.environ.get('AVS_VST3_BUFFER414','0')
    if not text.isascii() or not text.isdecimal() or len(text)>5:raise ValueError('Invalid VST3 buffer budget')
    n=int(text)
    if n and (n<256 or n>47872 or n%256):raise ValueError('VST3 buffer budget must be a multiple of 256, 256..47872')
    return n


def vst_fixed_buffer414(block,budget):
    # Pedalboard returns already compensated PCM in chronological order. Add a
    # known host delay once, and report precisely that delay to the AVS PDC.
    # Never insert a new gap after startup: missing output at the deadline fails.
    import numpy as np
    if not 256<=budget<=47872 or budget%256:raise ValueError('Invalid VST3 buffer budget')
    capacity=budget+256;queue=np.zeros((2,capacity),np.float32);used=budget;head=0
    reset=getattr(block,'reset412',None)
    def process(pcm,*args,**kwargs):
        nonlocal used,head
        if pcm.shape!=(2,256):raise ValueError('VST3 fixed buffer block size')
        result=np.asarray(block(pcm,*args,**kwargs),dtype=np.float32)
        if result.ndim!=2 or result.shape[0]!=2 or result.shape[1]>capacity or not np.isfinite(result).all():raise ValueError('Invalid VST3 buffered PCM')
        if used+result.shape[1]>capacity:raise ValueError('VST3 returned surplus PCM beyond submitted input')
        n=result.shape[1]
        if used+n<256:raise ValueError('VST3 buffered PCM deadline exceeded; reconnect with larger budget')
        # Ring FIFO: never shift the queued history on the audio path.
        tail=(head+used)%capacity;first=min(n,capacity-tail)
        queue[:,tail:tail+first]=result[:,:first]
        if first<n:queue[:,:n-first]=result[:,first:]
        used+=n
        out=np.empty((2,256),np.float32);first=min(256,capacity-head)
        out[:,:first]=queue[:,head:head+first]
        if first<256:out[:,first:]=queue[:,:256-first]
        head=(head+256)%capacity;used-=256
        return out
    process.__dict__.update(block.__dict__)
    process.latency388=budget
    def reset_buffer():
        nonlocal used,head
        if not callable(reset) or not reset():return False
        used=budget;head=0;queue.fill(0);return True
    process.reset412=reset_buffer
    return process


def vst_gui410(plug,block):
    if not callable(getattr(plug,'show_editor',None)):raise ValueError('VST3 editor unavailable')
    block.show_editor410=plug.show_editor

def run_vst_gui410(block,serve):
    # show_editor must be called on the main thread and blocks until closed.
    # Only the IPC thread calls process; do not capture state while the editor is active.
    # This opt-in path is not a guarantee that an arbitrary vendor editor is thread safe.
    import threading
    request=threading.Event();done=threading.Event();close=threading.Event()
    guard=threading.Lock();active=[False];failed=[False];errors=[]
    save=getattr(block,'save_state390',None)
    reset=getattr(block,'reset412',None)
    def open_gui():
        with guard:
            if done.is_set() or failed[0]:return False
            if not active[0]:
                active[0]=True;close.clear();request.set()
            return True # accepted, not proof of a displayed window
    def save_closed():
        with guard:
            if active[0]:raise ValueError('Close the VST3 editor before state capture')
            return save()
    block.open_gui405=open_gui;block.pump_gui405=lambda:None
    if callable(save):block.save_state390=save_closed
    def reset_closed():
        with guard:
            # Never reset while an experimental vendor GUI is open.
            return not active[0] and reset()
    if callable(reset):block.reset412=reset_closed
    def worker():
        try:serve()
        except BaseException as exc:errors.append(exc)
        finally:done.set();close.set();request.set()
    thread=threading.Thread(target=worker,name='AVS VST3 PCM IPC',daemon=True);thread.start()
    try:
        while not done.is_set():
            if not request.wait(.05):continue
            request.clear()
            if done.is_set():break
            try:block.show_editor410(close)
            except Exception as exc:
                print('VST3 editor failed: '+str(exc),file=sys.stderr)
                with guard:failed[0]=True
            finally:
                with guard:active[0]=False
    finally:
        close.set();thread.join(timeout=3)
        if thread.is_alive():raise RuntimeError('VST3 PCM worker did not terminate')
    if errors:raise errors[0]

def vst_parameters381(plug,metadata):
    # Stable sorted names within this plugin build. Values use the public normalized [0,1] API.
    if not plug.is_effect:raise ValueError('VST3 effect required')
    params=plug.parameters
    if len(params)>4096:raise ValueError('VST3 parameter limit')
    controls={}
    for i,key in enumerate(sorted(params)):
        param=params[key];value=float(param.raw_value)
        if not math.isfinite(value) or not 0<=value<=1:continue
        controls[i]=param
        metadata.append(dict(id=i,name=key,module='VST3 normalized',minimum=0,maximum=1,value=value,stepped=False))
    return controls

def vst_block381(plug,controls,pcm,automation,allow_short413=False,catchup418=0):
    import numpy as np
    n=pcm.shape[1];events=sorted(automation);pos=0;out=np.empty_like(pcm);parts=[];total=0
    # Pedalboard has no sample-offset parameter event API. Split at the event boundary.
    def render(end):
        nonlocal pos,total
        if end>pos:
            part=np.asarray(plug.process(np.ascontiguousarray(pcm[:,pos:end]),48000,buffer_size=256,reset=False),dtype=np.float32)
            if part.ndim!=2 or part.shape[0]!=2 or part.shape[1]>end-pos+catchup418 or not np.isfinite(part).all() or (not allow_short413 and part.shape[1]!=end-pos):raise ValueError('VST3 buffering incompatible with parameter processing')
            if allow_short413:
                total+=part.shape[1]
                if total>n+catchup418:raise ValueError('VST3 catch-up PCM exceeds budget')
                parts.append(part)
            else:out[:,pos:end]=part
            pos=end
    for offset,param,value in events:
        if not 0<=offset<n or param not in controls or not math.isfinite(value) or not 0<=value<=1:raise ValueError('Invalid VST3 parameter')
        render(offset);controls[param].raw_value=float(value)
    render(n)
    if allow_short413:
        return np.concatenate(parts,axis=1)
    return out

@contextmanager
def parameter_session381(path,name,metadata,saved_state390=None,live_gui405=False,offline413=False,buffer414=0):
    if path.suffix.lower()=='.clap':
        with clap_session(path,name,parameter_info=metadata,saved_state390=saved_state390,live_gui405=live_gui405) as block:yield block
    elif path.suffix.lower()=='.vst3':
        from pedalboard import load_plugin
        plug=load_plugin(str(path),plugin_name=name or None)
        # Pedalboard returns latency-compensated audio; never subtract reported latency a second time.
        has_state=hasattr(plug,'raw_state')
        if saved_state390 is not None:
            if not has_state or not 0<len(saved_state390)<=STATE_LIMIT390:raise ValueError('VST3 state unavailable or size limit')
            plug.raw_state=saved_state390
        controls=vst_parameters381(plug,metadata)
        def block(pcm,automation=()):return vst_block381(plug,controls,pcm,automation,offline413 or bool(buffer414),VstOfflineDebt420.LIMIT if offline413 else buffer414)
        def save():
            data=plug.raw_state
            if not isinstance(data,bytes) or not 0<len(data)<=STATE_LIMIT390:raise ValueError('VST3 state size')
            return data
        block.save_state390=save if has_state else None
        vst_latency_guard410(plug,block)
        if buffer414:block=vst_fixed_buffer414(block,buffer414)
        if live_gui405:vst_gui410(plug,block)
        yield block
    else:raise ValueError('VST3 or CLAP required')

def editor_state395(path,name,initial,out,instrument=False):
    # Edit a fresh instance, return opaque state only after the editor closes successfully.
    # The active AVS session is not modified until the caller validates and restores it.
    with initial.open('rb') as f:saved=f.read(STATE_LIMIT390+1)
    if not 0<len(saved)<=STATE_LIMIT390:raise ValueError('Invalid editor input state')
    if path.suffix.lower()=='.clap':
        with clap_session(path,name,instrument,editor=True,saved_state390=saved) as block:
            save=block.save_state390
            if not callable(save):raise ValueError('CLAP state unsupported')
            state=save()
    elif path.suffix.lower()=='.vst3':
        from pedalboard import load_plugin
        plug=load_plugin(str(path),plugin_name=name or None)
        if not (plug.is_instrument if instrument else plug.is_effect) or not hasattr(plug,'raw_state'):raise ValueError('VST3 editor state unsupported')
        plug.raw_state=saved
        plug.show_editor()
        state=plug.raw_state
    else:raise ValueError('VST3 or CLAP required')
    if not isinstance(state,bytes) or not 0<len(state)<=STATE_LIMIT390:raise ValueError('Editor output state size')
    with out.open('xb') as f:f.write(state)

def legacy_messages405(stream,instrument,state_protocol,limit):
    while True:
        raw=read_exact421(stream,4,True)
        if not raw:return
        if len(raw)!=4:raise ValueError('Truncated live header')
        n=struct.unpack('<I',raw)[0]
        if state_protocol and n in (0xffffffff,0xfffffffd):size=0
        elif n>limit:raise ValueError('Live event limit')
        else:size=n*4 if instrument else 2048+16*n
        data=read_exact421(stream,size)
        if len(data)!=size:raise ValueError('Truncated live block')
        yield n,data

def live_params381(path,name,latency_header=False,state_protocol390=False,live_gui405=False):
    # Independent protocol: header, stereo block, parameter events. Existing clients unchanged.
    import os,numpy as np
    output=os.fdopen(os.dup(sys.stdout.fileno()),'wb',buffering=0)
    os.dup2(sys.stderr.fileno(),sys.stdout.fileno())
    saved=None
    if state_protocol390:
        raw=read_exact421(sys.stdin.buffer,4)
        if len(raw)!=4:raise ValueError('Truncated state header')
        n=struct.unpack('<I',raw)[0]
        if n>STATE_LIMIT390:raise ValueError('State length limit')
        saved=read_exact421(sys.stdin.buffer,n) if n else None
        if n and len(saved)!=n:raise ValueError('Truncated state')
    with output,parameter_session381(path,name,[],saved,live_gui405,buffer414=vst_buffer_budget414(path,latency_header)) as block:
        write_all421(output,b'AVS389OK' if latency_header else b'AVS381OK')
        if latency_header:write_all421(output,struct.pack('<i',getattr(block,'latency388',-1)))
        if state_protocol390:write_all421(output,struct.pack('<I',int(callable(getattr(block,'save_state390',None)))))
        def serve():
            messages=live_messages405(sys.stdin.buffer,block,False) if live_gui405 else legacy_messages405(sys.stdin.buffer,False,state_protocol390,128)
            for count,data in messages:
                if state_protocol390 and count==0xfffffffd:
                    write_all421(output,struct.pack('<I',int(getattr(block,'reset412',lambda:False)())));continue
                if live_gui405 and count==0xfffffffe:
                    write_all421(output,struct.pack('<I',int(block.open_gui405())));continue
                if state_protocol390 and count==0xffffffff:
                    if live_gui405:block.pump_gui405()
                    try: state=block.save_state390()
                    except (ValueError,TypeError,AttributeError):write_all421(output,struct.pack('<I',0));continue
                    write_all421(output,struct.pack('<I',len(state))+state);continue
                pcm=np.frombuffer(data[:2048],dtype='<f4').reshape(256,2).T.copy()
                events=list(struct.iter_unpack('<IId',data[2048:]))
                result=np.asarray(block(pcm,automation=events),dtype=np.float32)
                if latency_header and not getattr(block,'latency_check389',lambda:True)():raise ValueError('Plugin latency changed; reconnect before PDC')
                if result.shape!=pcm.shape or not np.isfinite(result).all():raise ValueError('Invalid parameter output PCM')
                write_all421(output,np.clip(result.T,-1,1).astype('<f4').tobytes())
                if live_gui405:block.pump_gui405()
        if live_gui405 and hasattr(block,'show_editor410'):run_vst_gui410(block,serve)
        else:serve()


@contextmanager
def live_instrument377(path,name,saved=None,live_gui405=False,buffer414=0):
    if path.suffix.lower()=='.clap':
        with clap_session(path,name,True,saved_state390=saved,live_gui405=live_gui405) as block:yield block
    elif path.suffix.lower()=='.vst3':
        from pedalboard import load_plugin
        plug=load_plugin(str(path),plugin_name=name or None)
        if not plug.is_instrument:raise ValueError('Not an instrument')
        has_state=hasattr(plug,'raw_state')
        if saved is not None:
            if not has_state:raise ValueError('Instrument state unsupported')
            plug.raw_state=saved
        def block(pcm,notes):
            midi=[(bytes([(0x90 if on else 0x80)|ch,key,v]),offset/48000) for offset,on,ch,key,v in notes]
            return plug.process(midi,duration=256/48000,sample_rate=48000,num_channels=2,buffer_size=256,reset=False)
        def save():
            data=plug.raw_state
            if not isinstance(data,bytes) or not 0<len(data)<=STATE_LIMIT390:raise ValueError('Instrument state size')
            return data
        block.save_state390=save if has_state else None
        vst_latency_guard410(plug,block)
        if buffer414:block=vst_fixed_buffer414(block,buffer414)
        if live_gui405:vst_gui410(plug,block)
        yield block
    else:raise ValueError('VST3 or CLAP required')

def live_instrument_main377(path,name,latency_header397=False,state_protocol399=False,live_gui405=False):
    import os,numpy as np
    output=os.fdopen(os.dup(sys.stdout.fileno()),'wb',buffering=0)
    os.dup2(sys.stderr.fileno(),sys.stdout.fileno())
    saved=None
    if state_protocol399:
        raw=read_exact421(sys.stdin.buffer,4)
        if len(raw)!=4:raise ValueError('Truncated instrument state header')
        n=struct.unpack('<I',raw)[0]
        if n>STATE_LIMIT390:raise ValueError('Instrument state length')
        saved=read_exact421(sys.stdin.buffer,n) if n else None
        if n and len(saved)!=n:raise ValueError('Truncated instrument state')
    with output,live_instrument377(path,name,saved,live_gui405,buffer414=vst_buffer_budget414(path,latency_header397)) as block:
        write_all421(output,b'AVS399OK' if state_protocol399 else b'AVS397OK' if latency_header397 else b'AVS377OK')
        if latency_header397:write_all421(output,struct.pack('<i',getattr(block,'latency388',-1)))
        if state_protocol399:write_all421(output,struct.pack('<I',int(callable(getattr(block,'save_state390',None)))))
        pcm=np.zeros((2,256),dtype=np.float32)
        def serve():
            messages=live_messages405(sys.stdin.buffer,block,True) if live_gui405 else legacy_messages405(sys.stdin.buffer,True,state_protocol399,4608 if state_protocol399 else 128)
            for n,data in messages:
                if state_protocol399 and n==0xfffffffd:
                    write_all421(output,struct.pack('<I',int(getattr(block,'reset412',lambda:False)())));continue
                if live_gui405 and n==0xfffffffe:
                    write_all421(output,struct.pack('<I',int(block.open_gui405())));continue
                if state_protocol399 and n==0xffffffff:
                    if live_gui405:block.pump_gui405()
                    try: state=block.save_state390()
                    except (ValueError,TypeError,AttributeError):write_all421(output,struct.pack('<I',0));continue
                    write_all421(output,struct.pack('<I',len(state))+state);continue
                notes=[]
                for ch,key,velocity,offset in struct.iter_unpack('BBBB',data):
                    if ch>15 or key>127 or velocity>127:raise ValueError('Invalid MIDI event')
                    notes.append((offset,velocity>0,ch,key,velocity))
                result=np.asarray(block(pcm,sorted(notes,key=lambda e:e[0])),dtype=np.float32)
                if latency_header397 and not getattr(block,'latency_check389',lambda:True)():raise ValueError('Instrument latency changed; reconnect')
                if result.shape!=pcm.shape or not np.isfinite(result).all():raise ValueError('Unsupported buffering or invalid instrument PCM')
                write_all421(output,np.clip(result.T,-1,1).astype('<f4').tobytes())
                if live_gui405:block.pump_gui405()
        if live_gui405 and hasattr(block,'show_editor410'):run_vst_gui410(block,serve)
        else:serve()


def publish_new401(temp,out):
    # Publish only a complete file; never replace a destination created meanwhile.
    if os.name=='nt':temp.rename(out)
    else:os.link(temp,out)

def render_instrument(path,plan_path,out,name,editor=False):
    import base64
    import numpy as np
    if plan_path.stat().st_size>4*1024*1024:raise ValueError('MIDI plan too large')
    plan=json.loads(plan_path.read_text(encoding='utf-8'));frames=plan['frames'];notes=plan['notes']
    saved=None
    if plan.get('state') is not None:
        saved=base64.b64decode(plan['state'],validate=True)
        if not 0<len(saved)<=STATE_LIMIT390:raise ValueError('Instrument state size')
    if type(frames) is not int or not 1<=frames<=48000*180 or not 1<=len(notes)<=12000:raise ValueError('MIDI plan size')
    events=[];held={}
    for row in notes:
        start,end,ch,key,velocity=row
        if any(type(v) is not int for v in row) or not(0<=start<end<=frames and 0<=ch<16 and 0<=key<128 and 1<=velocity<=127):raise ValueError('Invalid MIDI note')
        events.extend([(start,True,ch,key,velocity),(end,False,ch,key,0)])
    events.sort(key=lambda e:(e[0],e[1]))
    for _,on,ch,key,_ in events:
        if on and held.get((ch,key)):raise ValueError('Overlapping identical MIDI notes')
        held[ch,key]=on
    if path.suffix.lower()=='.clap':
        cursor=0;audible=False;written=0
        if out.exists():raise FileExistsError(str(out))
        fd,tmp=tempfile.mkstemp(prefix=out.name+'.',suffix='.part',dir=out.parent);os.close(fd);temp=pathlib.Path(tmp)
        try:
            with clap_session(path,name,True,editor=editor,saved_state390=saved) as block, temp.open('wb') as raw, wave.open(raw,'wb') as w:
                w.setnchannels(2);w.setsampwidth(2);w.setframerate(48000);w.setnframes(frames)
                latency=block.latency388
                for start in range(0,frames+latency,256):
                    ev=[]
                    while cursor<len(events) and events[cursor][0]<start+256:
                        at,on,ch,key,v=events[cursor];ev.append((at-start,on,ch,key,v));cursor+=1
                    if len(ev)>128:raise ValueError('MIDI block event limit')
                    pcm=np.asarray(block(np.zeros((2,256),np.float32),ev),dtype=np.float32)
                    if pcm.shape!=(2,256) or not np.isfinite(pcm).all() or not block.latency_check389():raise ValueError('Invalid instrument output or latency change')
                    lo=max(start,latency);hi=min(start+256,frames+latency)
                    if hi>lo:
                        samples=pcm[:,lo-start:hi-start];audible|=bool(np.any(np.abs(samples)>1e-6));written+=hi-lo
                        w.writeframesraw(np.rint(np.clip(samples.T,-1,32767/32768)*32768).astype('<i2').tobytes())
                if written!=frames or not audible:raise ValueError('Instrument output invalid or silent')
            publish_new401(temp,out)
        finally:
            if temp.exists():temp.unlink()
        return
    elif path.suffix.lower()=='.vst3':
        from pedalboard import load_plugin
        plug=load_plugin(str(path),plugin_name=name or None)
        if not plug.is_instrument:raise ValueError('Not an instrument')
        if saved is not None:
            if not hasattr(plug,'raw_state'):raise ValueError('Instrument state unsupported')
            plug.raw_state=saved
        if editor:plug.show_editor()
        # MIDI timestamps are relative to each submitted block; preserve the
        # plugin instance and its notes across calls. Output is already PDC'd.
        if out.exists():raise FileExistsError(str(out))
        fd,tmp=tempfile.mkstemp(prefix=out.name+'.',suffix='.part',dir=out.parent);os.close(fd);temp=pathlib.Path(tmp)
        def marker():pass
        vst_latency_guard410(plug,marker)
        cursor=written=0;audible=False;debt=VstOfflineDebt420()
        try:
            with wave.open(str(temp),'wb') as w:
                w.setnchannels(2);w.setsampwidth(2);w.setframerate(48000);w.setnframes(frames)
                for start in range(0,frames+48000+256,256):
                    if start>=frames and written==frames:break
                    midi=[]
                    while cursor<len(events) and events[cursor][0]<start+256:
                        at,on,ch,key,v=events[cursor];cursor+=1
                        midi.append((bytes([(0x90 if on else 0x80)|ch,key,v]),(at-start)/48000))
                    if len(midi)>128:raise ValueError('MIDI block event limit')
                    pcm=np.asarray(plug.process(midi,duration=256/48000,sample_rate=48000,num_channels=2,buffer_size=256,reset=False),dtype=np.float32)
                    if not marker.latency_check389():raise ValueError('VST3 instrument latency change')
                    debt.accept(pcm,256)
                    take=min(frames-written,pcm.shape[1]);samples=pcm[:,:take];written+=take
                    audible|=bool(np.any(np.abs(samples)>1e-6))
                    w.writeframesraw(np.rint(np.clip(samples.T,-1,32767/32768)*32768).astype('<i2').tobytes())
                if written!=frames or not audible:raise ValueError('VST3 instrument latency drain incomplete or silent')
            publish_new401(temp,out)
        finally:
            if temp.exists():temp.unlink()
    else:raise ValueError('VST3 or CLAP required')


def automation_plan380(path,frames):
    if path.stat().st_size>1024*1024:raise ValueError('Automation plan too large')
    rows=json.loads(path.read_text(encoding='utf-8'))
    if not isinstance(rows,list) or not 1<=len(rows)<=8192:raise ValueError('Automation row count')
    events=[];seen=set()
    for row in rows:
        if not isinstance(row,list) or len(row)!=3:raise ValueError('Automation row format')
        frame,param,value=row
        if type(frame) is not int or type(param) is not int or type(value) not in (float,int) or not 0<=frame<frames or not 0<=param<0xffffffff or not math.isfinite(value) or (frame,param) in seen:raise ValueError('Invalid automation point')
        seen.add((frame,param));events.append((frame,param,float(value)))
    return sorted(events)

def automate380(path,source,out,name,plan):
    import numpy as np
    with wave.open(str(source),'rb') as w:
        if w.getsampwidth()!=2 or w.getframerate()!=48000 or w.getnchannels()!=2 or not 1<=w.getnframes()<=48000*180:raise ValueError('48 kHz stereo PCM16 required')
        frames=w.getnframes();pcm=np.frombuffer(w.readframes(frames),dtype='<i2').reshape(-1,2).T.astype(np.float32)/32768
    events=automation_plan380(plan,frames);metadata=[];result=np.empty_like(pcm);cursor=0
    with parameter_session381(path,name,metadata) as block:
        for start in range(0,frames,256):
            n=min(256,frames-start);points=[]
            while cursor<len(events) and events[cursor][0]<start+n:
                at,param,value=events[cursor];points.append((at-start,param,value));cursor+=1
            result[:,start:start+n]=block(pcm[:,start:start+n],automation=points)
    if not np.isfinite(result).all():raise ValueError('Nonfinite automation PCM')
    with wave.open(str(out),'wb') as w:w.setnchannels(2);w.setsampwidth(2);w.setframerate(48000);w.writeframes(np.rint(np.clip(result.T,-1,32767/32768)*32768).astype('<i2').tobytes())

def timeline_mode394(encoded):
    if encoded is None:return 'step'
    if not isinstance(encoded,str) or len(encoded)>16384:raise ValueError('Invalid timeline automation')
    raw=json.loads(encoded)
    if isinstance(raw,list):return 'step'
    if not isinstance(raw,dict) or raw.get('mode') not in ('step','linear','smooth','bezier') or not isinstance(raw.get('points'),list):raise ValueError('Invalid curve mode')
    if raw['mode']=='bezier':timeline_handles396(encoded)
    return raw['mode']

def timeline_handles396(encoded):
    h=json.loads(encoded).get('handles')
    if not isinstance(h,list) or len(h)!=4 or any(type(v) not in (int,float) or not math.isfinite(v) or not 0<=v<=1 for v in h) or h[0]>h[2]:raise ValueError('Invalid Bezier handles')
    return h

def timeline_segments397(encoded,points):
    if encoded is None:return {}
    raw=json.loads(encoded)
    if not isinstance(raw,dict) or 'segments' not in raw:return {}
    rows=raw['segments']
    if raw.get('mode')!='bezier' or not isinstance(rows,list) or len(rows)>512:raise ValueError('Invalid Bezier segments')
    groups=timeline_curve_groups394(points);outgoing={(f,i) for i,frames,_ in groups for f in frames[:-1]};result={}
    for row in rows:
        if not isinstance(row,list) or len(row)!=6 or type(row[0]) is not int or type(row[1]) is not int:raise ValueError('Invalid Bezier segment shape')
        key=tuple(row[:2]);h=row[2:]
        if key not in outgoing or key in result or any(type(v) not in (int,float) or not math.isfinite(v) or not 0<=v<=1 for v in h) or h[0]>h[2]:raise ValueError('Invalid Bezier segment')
        result[key]=h
    return result

def bezier396(h,t):
    if t<=0:return 0.
    if t>=1:return 1.
    def cubic(a,b,u):return 3*(1-u)**2*u*a+3*(1-u)*u*u*b+u*u*u
    lo,hi=0.,1.
    for _ in range(24):
        m=(lo+hi)*.5
        if cubic(h[0],h[2],m)<t:lo=m
        else:hi=m
    return cubic(h[1],h[3],(lo+hi)*.5)

def timeline_automation392(encoded,allowed):
    if encoded is None:return []
    mode=timeline_mode394(encoded)
    if not isinstance(encoded,str) or len(encoded)>1024*1024:raise ValueError('Invalid timeline automation')
    rows=json.loads(encoded)
    if isinstance(rows,dict):rows=rows['points']
    if not isinstance(rows,list) or not 1<=len(rows)<=512:raise ValueError('Timeline automation count')
    seen=set();starts=set();points=[]
    for row in rows:
        if not isinstance(row,list) or len(row)!=3:raise ValueError('Timeline automation row')
        frame,ident,value=row;meta=allowed.get(ident) if type(ident) is int else None
        if type(frame) is not int or not 0<=frame<(1<<48) or meta is None or type(value) not in (int,float) or not math.isfinite(value) or not meta['minimum']<=value<=meta['maximum'] or (meta['stepped'] and (mode!='step' or value!=int(value))) or (frame,ident) in seen:raise ValueError('Timeline automation point')
        seen.add((frame,ident));points.append((frame,ident,float(value)))
        if frame==0:starts.add(ident)
    if len(starts)>32 or any(ident not in starts for _,ident,_ in points):raise ValueError('Timeline automation must start at zero')
    points.sort();left=0
    for right,point in enumerate(points):
        while point[0]-points[left][0]>=256:left+=1
        if right-left+1>(96 if mode=='step' else 64):raise ValueError('Timeline automation block limit')
    timeline_segments397(encoded,points)
    return points

def timeline_curve_groups394(points):
    from bisect import bisect_right
    groups={}
    for f,i,v in points:groups.setdefault(i,[]).append((f,v))
    return [(i,[p[0] for p in g],[p[1] for p in g]) for i,g in sorted(groups.items())]

def timeline_curve_block394(groups,mode,frame,handles=None,segments=None):
    from bisect import bisect_right,bisect_left
    if frame<=-256:return []
    result={};stride=32
    while len(groups)*(256//stride)>64:stride*=2
    for ident,frames,values in groups:
        for offset in range(0,256,stride):
            at=frame+offset
            if at<0:continue
            i=max(0,bisect_right(frames,at)-1)
            value=values[i]
            if i+1<len(frames) and at>frames[i]:
                t=(at-frames[i])/(frames[i+1]-frames[i])
                if mode=='smooth':t=t*t*(3-2*t)
                elif mode=='bezier':t=bezier396((segments or {}).get((frames[i],ident),handles),t)
                value=value*(1-t)+values[i+1]*t
            result[offset,ident]=value
        for i in range(bisect_left(frames,frame),bisect_left(frames,frame+256)):
            result[frames[i]-frame,ident]=values[i]
    return [(offset,ident,value) for (offset,ident),value in sorted(result.items())]

def float_stem387(path,source,out,name,settings):
    import numpy as np
    if settings.stat().st_size>4*1024*1024:raise ValueError('FX settings too large')
    spec=json.loads(settings.read_text(encoding='utf-8'))
    if not isinstance(spec,list) or len(spec)!=1 or pathlib.Path(spec[0]['path']).resolve(strict=True)!=path or spec[0]['name']!=name:raise ValueError('FX settings identity mismatch')
    values=spec[0]['values'];size=source.stat().st_size
    if not isinstance(values,dict) or len(values)>128 or not 8<=size<=48000*21600*8 or size%8:raise ValueError('Invalid FX stem')
    metadata=[]
    import base64
    encoded=spec[0].get('state')
    saved=None if encoded is None else base64.b64decode(encoded,validate=True)
    if saved is not None and not 0<len(saved)<=STATE_LIMIT390:raise ValueError('Invalid saved state')
    with parameter_session381(path,name,metadata,saved,offline413=True) as block:
        allowed={int(row['id']):row for row in metadata};events=[]
        for key,value in values.items():
            ident=int(key);row=allowed.get(ident)
            if row is None or type(value) not in (float,int) or not math.isfinite(value) or not row['minimum']<=value<=row['maximum'] or (row['stepped'] and value!=int(value)):raise ValueError('Invalid saved parameter')
            events.append((0,ident,float(value)))
        encoded=spec[0].get('automation');points=timeline_automation392(encoded,allowed);mode=timeline_mode394(encoded);groups=timeline_curve_groups394(points);handles=timeline_handles396(encoded) if mode=='bezier' else None;segments=timeline_segments397(encoded,points);auto_ids={p[1] for p in points};cursor=0
        if out.exists():raise FileExistsError(str(out))
        fd,tmp=tempfile.mkstemp(prefix=out.name+'.',suffix='.part',dir=out.parent);os.close(fd);temp=pathlib.Path(tmp)
        try:
            with source.open('rb') as src,temp.open('wb') as dst:
                delay=max(0,getattr(block,'latency388',0))*8
                vst=path.suffix.lower()=='.vst3';written=0;debt=VstOfflineDebt420()
                # Pedalboard can return fewer samples while filling its latency buffer.
                # Those samples are already latency compensated; append in order, never pad each block.
                # Permit up to one second of drain, matching the supported reported latency range.
                stop=size+delay+(48000*8+2048 if vst else 0)
                for offset in range(0,stop,2048):
                    if vst and offset>=size and written==size:break
                    length=max(0,min(2048,size-offset));data=src.read(length)
                    if len(data)!=length:raise ValueError('Truncated stem')
                    pcm=np.frombuffer(data.ljust(2048,b'\0'),dtype='<f4').reshape(256,2).T.copy()
                    if not np.isfinite(pcm).all():raise ValueError('Nonfinite stem')
                    frame=offset//8;current=[e for e in events if e[1] not in auto_ids] if offset==0 else []
                    if mode!='step':current.extend(timeline_curve_block394(groups,mode,frame,handles,segments))
                    else:
                        while cursor<len(points) and points[cursor][0]<frame+256:
                            at,ident,value=points[cursor];cursor+=1
                            if at<size//8:current.append((at-frame,ident,value))
                    result=np.asarray(block(pcm,automation=sorted(current)),dtype=np.float32)
                    if not getattr(block,'latency_check389',lambda:True)():raise ValueError('Plugin latency changed during export')
                    if vst:
                        debt.accept(result,256)
                        data=result.T.astype('<f4').tobytes();take=min(size-written,len(data));dst.write(data[:take]);written+=take
                    else:
                        if result.shape!=pcm.shape or not np.isfinite(result).all():raise ValueError('Invalid FX output')
                        start=max(0,delay-offset);end=min(2048,size+delay-offset)
                        if end>start:dst.write(result.T.astype('<f4').tobytes()[start:end])
                if vst and written!=size:raise ValueError('VST3 latency drain incomplete')
            if temp.stat().st_size!=size:raise ValueError('FX output length mismatch')
            publish_new401(temp,out)
        finally:
            if temp.exists():temp.unlink()


def parameters380(path,name,saved=None):
    metadata=[]
    with parameter_session381(path,name,metadata,saved):pass
    print(json.dumps(metadata,ensure_ascii=True,allow_nan=False))

def main(editor=False):
    import numpy as np
    if len(sys.argv)!=5:raise ValueError('plugin.py PLUGIN IN.wav OUT.wav PLUGIN_ID_OR_NAME')
    path=pathlib.Path(sys.argv[1]).resolve(strict=True);source=pathlib.Path(sys.argv[2]);out=pathlib.Path(sys.argv[3]);name=sys.argv[4]
    with wave.open(str(source),'rb') as w:
        if w.getsampwidth()!=2 or w.getframerate()!=48000 or w.getnchannels() not in (1,2) or not 1<=w.getnframes()<=48000*180:raise ValueError('48 kHz PCM16 mono/stereo <=180 seconds required')
        pcm=np.frombuffer(w.readframes(w.getnframes()),dtype='<i2').astype(np.float32).reshape(-1,w.getnchannels()).T/32768
    if pcm.shape[0]==1:pcm=np.repeat(pcm,2,axis=0)
    if path.suffix.lower()=='.vst3':
        from pedalboard import load_plugin
        plug=load_plugin(str(path),plugin_name=name or None)
        if not plug.is_effect:raise ValueError('VST3 instrument is not an audio effect')
        if editor:plug.show_editor()
        result=plug.process(np.ascontiguousarray(pcm),48000,buffer_size=512,reset=True)
    elif path.suffix.lower()=='.clap':result=clap_process(path,pcm,name,editor=editor)
    else:raise ValueError('VST3 or CLAP required')
    if result.shape!=pcm.shape or not np.isfinite(result).all():raise ValueError('Unexpected plugin output shape or nonfinite PCM')
    with wave.open(str(out),'wb') as w:w.setnchannels(2);w.setsampwidth(2);w.setframerate(48000);w.writeframes(np.rint(np.clip(result.T,-1,32767/32768)*32768).astype('<i2').tobytes())
if __name__=='__main__':
    if len(sys.argv)==4 and sys.argv[1]=='--live':live_main(pathlib.Path(sys.argv[2]).resolve(strict=True),sys.argv[3])
    elif len(sys.argv)==7 and sys.argv[1]=='--float-stem387':float_stem387(pathlib.Path(sys.argv[2]).resolve(strict=True),pathlib.Path(sys.argv[3]),pathlib.Path(sys.argv[4]),sys.argv[5],pathlib.Path(sys.argv[6]))
    elif len(sys.argv)==4 and sys.argv[1] in ('--live-params405','--live-instrument405'):
        path=pathlib.Path(sys.argv[2]).resolve(strict=True)
        if editor_api406() is None or not (path.suffix.lower()=='.clap' or (path.suffix.lower()=='.vst3' and os.environ.get('AVS_VST3_LIVE_GUI410')=='1')):raise RuntimeError('Live floating editor requires supported desktop GUI and CLAP or opt-in VST3')
        (live_params381 if sys.argv[1]=='--live-params405' else live_instrument_main377)(path,sys.argv[3],True,True,True)
    elif len(sys.argv)==4 and sys.argv[1]=='--live-params390':live_params381(pathlib.Path(sys.argv[2]).resolve(strict=True),sys.argv[3],True,True)
    elif len(sys.argv)==4 and sys.argv[1]=='--live-params389':live_params381(pathlib.Path(sys.argv[2]).resolve(strict=True),sys.argv[3],True)
    elif len(sys.argv)==4 and sys.argv[1]=='--live-params':live_params381(pathlib.Path(sys.argv[2]).resolve(strict=True),sys.argv[3])
    elif len(sys.argv)==4 and sys.argv[1]=='--live-instrument399':live_instrument_main377(pathlib.Path(sys.argv[2]).resolve(strict=True),sys.argv[3],True,True)
    elif len(sys.argv)==4 and sys.argv[1] in ('--live-instrument','--live-instrument397'):live_instrument_main377(pathlib.Path(sys.argv[2]).resolve(strict=True),sys.argv[3],sys.argv[1]=='--live-instrument397')
    elif len(sys.argv)==6 and sys.argv[1]=='--instrument':render_instrument(pathlib.Path(sys.argv[2]).resolve(strict=True),pathlib.Path(sys.argv[3]),pathlib.Path(sys.argv[4]),sys.argv[5])
    elif len(sys.argv)==5 and sys.argv[1]=='--params-state201':
        with pathlib.Path(sys.argv[4]).open('rb') as f: saved=f.read(STATE_LIMIT390+1)
        if not 0<len(saved)<=STATE_LIMIT390:raise ValueError('Invalid parameter state size')
        parameters380(pathlib.Path(sys.argv[2]).resolve(strict=True),sys.argv[3],saved)
    elif len(sys.argv)==4 and sys.argv[1]=='--params':parameters380(pathlib.Path(sys.argv[2]).resolve(strict=True),sys.argv[3])
    elif len(sys.argv)==7 and sys.argv[1]=='--automate':automate380(pathlib.Path(sys.argv[2]).resolve(strict=True),pathlib.Path(sys.argv[3]),pathlib.Path(sys.argv[4]),sys.argv[5],pathlib.Path(sys.argv[6]))
    elif len(sys.argv)==6 and sys.argv[1]=='--editor-instrument-state399':editor_state395(pathlib.Path(sys.argv[2]).resolve(strict=True),sys.argv[3],pathlib.Path(sys.argv[4]),pathlib.Path(sys.argv[5]),True)
    elif len(sys.argv)==6 and sys.argv[1]=='--editor-state395':editor_state395(pathlib.Path(sys.argv[2]).resolve(strict=True),sys.argv[3],pathlib.Path(sys.argv[4]),pathlib.Path(sys.argv[5]))
    elif len(sys.argv)==6 and sys.argv[1]=='--editor-instrument':render_instrument(pathlib.Path(sys.argv[2]).resolve(strict=True),pathlib.Path(sys.argv[3]),pathlib.Path(sys.argv[4]),sys.argv[5],True)
    elif len(sys.argv)==6 and sys.argv[1]=='--editor-effect':
        del sys.argv[1];main(True)
    else:main()
