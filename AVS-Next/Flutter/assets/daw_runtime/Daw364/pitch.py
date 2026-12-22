"""AVS: bounded offline per-note pitch/formant editing, using an approved R3 library.
Original WAV is never modified. Timing stays fixed; no polyphonic separation.
"""
import array, ctypes as C, json, math, pathlib, sys, wave
RATE=48000
LIMIT=60*RATE

def bind(lib,name,args,ret):
    f=getattr(lib,'rubberband_'+name); f.argtypes=args; f.restype=ret; return f

class R3:
    def __init__(self,path):
        self.lib=C.CDLL(str(path)); p=C.c_void_p; u=C.c_uint; d=C.c_double; i=C.c_int
        self.new=bind(self.lib,'new',[u,u,i,d,d],p)
        self.delete=bind(self.lib,'delete',[p],None)
        self.engine=bind(self.lib,'get_engine_version',[p],i)
        self.formant=bind(self.lib,'set_formant_scale',[p,d],None)
        self.expected=bind(self.lib,'set_expected_input_duration',[p,u],None)
        self.block=bind(self.lib,'set_max_process_size',[p,u],None)
        self.available=bind(self.lib,'available',[p],i)
        self.ptr=C.POINTER(C.c_float); pp=C.POINTER(self.ptr)
        self.study=bind(self.lib,'study',[p,pp,u,i],None)
        self.process=bind(self.lib,'process',[p,pp,u,i],None)
        self.retrieve=bind(self.lib,'retrieve',[p,pp,u],u)
    def render(self, channels, rate, pitch, formant):
        n=len(channels[0]); count=len(channels)
        # Offline, R3 finer engine, single threaded, formant preserved at scale 1.
        state=self.new(rate,count,0x20000000|0x01000000|0x00010000,1.,pitch)
        if not state: raise RuntimeError('Rubber Band init failed')
        try:
            if self.engine(state)!=3: raise RuntimeError('Rubber Band R3 required')
            self.formant(state,formant); self.expected(state,n); self.block(state,1024)
            def feed(fn,a,b):
                buffers=[(C.c_float*(b-a))(*ch[a:b]) for ch in channels]
                ptrs=(self.ptr*count)(*(C.cast(x,self.ptr) for x in buffers))
                fn(state,ptrs,b-a,int(b==n))
            for a in range(0,n,1024): feed(self.study,a,min(n,a+1024))
            out=[array.array('f') for _ in channels]
            def drain():
                while (k:=self.available(state))>0:
                    if len(out[0])+k>n+rate: raise RuntimeError('output limit')
                    buffers=[(C.c_float*k)() for _ in channels]; ptrs=(self.ptr*count)(*(C.cast(x,self.ptr) for x in buffers))
                    got=self.retrieve(state,ptrs,k)
                    if not 0<got<=k: raise RuntimeError('output stalled')
                    for dest,buf in zip(out,buffers): dest.extend(buf[:got])
            for a in range(0,n,1024): feed(self.process,a,min(n,a+1024)); drain()
            drain()
            if self.available(state)!=-1 or abs(len(out[0])-n)>rate//10: raise RuntimeError('unexpected native duration')
            return [(ch+array.array('f',[0])*max(0,n-len(ch)))[:n] for ch in out]
        finally: self.delete(state)

def run(source,output,config,lib):
    if output.exists(): raise ValueError('output exists')
    if not lib.is_absolute() or not lib.is_file(): raise ValueError('managed library required')
    with wave.open(str(source),'rb') as w:
        rate=w.getframerate(); count=w.getnchannels(); n=w.getnframes()
        if w.getsampwidth()!=2 or count not in (1,2) or not 16000<=rate<=96000 or not 0<n<=rate*60: raise ValueError('PCM16 mono/stereo, <=60 seconds')
        raw=array.array('h'); raw.frombytes(w.readframes(n))
    if sys.byteorder!='little': raw.byteswap()
    if len(raw)!=n*count: raise ValueError('truncated input')
    channels=[array.array('f',(v/32768 for v in raw[c::count])) for c in range(count)]
    result=[ch[:] for ch in channels]; rb=R3(lib); prev=0
    if not isinstance(config,list) or len(config)>1200: raise ValueError('segment limit')
    for row in config:
        a,b=round(row['start']*rate),round(row['end']*rate); sem=row['pitch']; form=row['formant']
        if not all(math.isfinite(x) for x in (sem,form)) or not -12<=sem<=12 or not -12<=form<=12 or not prev<=a<b<=n: raise ValueError('invalid segment')
        prev=b
        if abs(sem)<1e-8 and abs(form)<1e-8: continue
        context=round(.1*rate); lo=max(0,a-context); hi=min(n,b+context)
        shifted=rb.render([ch[lo:hi] for ch in channels],rate,2**(sem/12),2**(form/12))
        fade=max(1,min(round(.012*rate),(b-a)//2))
        for c in range(count):
            for j in range(a,b):
                g=min(1,(j-a)/fade,(b-1-j)/fade); v=shifted[c][j-lo]
                if not math.isfinite(v): raise ValueError('nonfinite output')
                result[c][j]=channels[c][j]*(1-g)+v*g
    pcm=array.array('h',(max(-32768,min(32767,round(result[c][j]*32768))) for j in range(n) for c in range(count)))
    if sys.byteorder!='little': pcm.byteswap()
    with wave.open(str(output),'wb') as w: w.setnchannels(count); w.setsampwidth(2); w.setframerate(rate); w.writeframes(pcm.tobytes())

if __name__=='__main__':
    try:
        source,output,request,lib=map(pathlib.Path,sys.argv[1:]); run(source,output,json.loads(request.read_text(encoding='utf-8')),lib)
    except Exception as e: print(str(e),file=sys.stderr); sys.exit(1)
