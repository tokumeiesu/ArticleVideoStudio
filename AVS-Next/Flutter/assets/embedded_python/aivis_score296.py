"""Port of Foundation StudioModelSinging441.FitNote, StudioMusicPitch354.Analyze
and AudioDspFix33.MixSource415. Mono 24 kHz adaptation, no singing-trained model.
Only bundled code. Pitch estimation and WSOLA are approximate.
"""
import io, json, math, os, pathlib, struct, wave
from array import array

RATE = 24000
MAX_SECONDS = 12


def _read(wav):
    if not 44 <= len(wav) <= 4*1024*1024 or wav[:4] != b'RIFF' or wav[8:12] != b'WAVE' or struct.unpack_from('<I',wav,4)[0]+8 != len(wav):
        raise ValueError('invalid source RIFF')
    with wave.open(io.BytesIO(wav),'rb') as f:
        ch, width, rate, frames = f.getnchannels(), f.getsampwidth(), f.getframerate(), f.getnframes()
        if ch not in (1,2) or width != 2 or not 16000 <= rate <= 48000 or not 1 <= frames <= rate*MAX_SECONDS:
            raise ValueError('bounded PCM16 source required')
        raw=f.readframes(frames)
    if len(raw)!=frames*ch*2:raise ValueError('truncated source')
    pcm=array('h');pcm.frombytes(raw)
    if struct.pack('=H',1)!=b'\x01\x00':pcm.byteswap()
    mono=[sum(pcm[i:i+ch])/(32768*ch) for i in range(0,len(pcm),ch)]
    def read(p):
        i=int(p);return mono[i]+(mono[min(i+1,frames-1)]-mono[i])*(p-i)
    return [read(i*rate/RATE) for i in range(max(1,int(frames*RATE/rate)))]


def estimate_midi(source,check=lambda:None):
    # Same 8 kHz analysis clock and correlation / first strong peak as 354.
    mono=[sum(source[i:i+3])/3 for i in range(0,len(source)-2,3)]
    result=[];window=400;minlag=10;maxlag=133
    for start in range(0,len(mono)-window-maxlag,400):
        check();block=mono[start:start+window];mean=sum(block)/window
        x=[v-mean for v in block];power=sum(v*v for v in x)
        if power/window<.00001:continue
        corr=[0.]*(maxlag+2)
        for lag in range(minlag,maxlag+2):
            y=[v-mean for v in mono[start+lag:start+lag+window]]
            corr[lag]=sum(a*b for a,b in zip(x,y))/math.sqrt(max(1e-18,power*sum(v*v for v in y)))
        peaks=[k for k in range(minlag+1,maxlag+1) if corr[k]>=corr[k-1] and corr[k]>=corr[k+1]]
        peak=max((corr[k] for k in peaks),default=0.)
        if peak<.72:continue
        best=next(k for k in peaks if corr[k]>=peak*.92)
        a,b,c=corr[best-1:best+2];den=a-2*b+c
        off=0 if abs(den)<1e-9 else max(-.5,min(.5,.5*(a-c)/den))
        midi=69+12*math.log2(8000/(best+off)/440)
        if b>=.75 and 24<=midi<=96:result.append(midi)
    result.sort()
    return result[len(result)//2] if result else None


def fit_note(wav, midi, intensity, frames, check=lambda:None):
    if type(midi)!=int or not 24<=midi<=96 or type(intensity)!=int or not 1<=intensity<=100 or type(frames)!=int or not 975<=frames<=240000:
        raise ValueError('note bounds')
    source=_read(wav);check();measured=estimate_midi(source,check);check()
    factor=1 if measured is None else 2**((midi-measured)/12)
    shifted=max(1,round(len(source)/factor))
    # All WSOLA read positions are integers. Precompute their exact prior
    # interpolation values, including the search/tail padding region.
    def interpolate(p):
        p*=factor
        if not 0<=p<len(source):return 0.
        i=int(p);return source[i]+(source[min(i+1,len(source)-1)]-source[i])*(p-i)
    # Bound the temporary float array; pathological pitch ratios keep the old path.
    if shifted<=480000:
        resampled=[interpolate(i) for i in range(shifted+481)]
        def read(p):return resampled[p] if 0<=p<len(resampled) else 0.
    else:read=interpolate
    # Legacy WSOLA: 20 ms grain, 10 ms hop, 5 ms search; mono at 24kHz.
    hop=240;search=120;tail=[0.]*hop;out=[];speed=shifted/frames
    if shifted==frames:
        out=[read(i) for i in range(frames)]
    else:
        for at in range(0,frames,hop):
            check();expected=at*speed;best=round(min(shifted,max(0,expected)))
            if at and expected<shifted:
                score=-math.inf
                for candidate in range(max(0,best-search),min(shifted-1,best+search)+1,2):
                    dot=a2=b2=0.
                    for k in range(0,hop,4):
                        a,b=tail[k],read(candidate+k);dot+=a*b;a2+=a*a;b2+=b*b
                    sim=dot/math.sqrt(max(1e-20,a2*b2))-.002*abs(candidate-expected)/search
                    if sim>score:score=sim;best=candidate
            for k in range(min(hop,frames-at)):
                f=1 if not at else k/hop;out.append(tail[k]*(1-f)+read(best+k)*f)
            tail=[read(best+hop+k) for k in range(hop)]
    ramp=min(120,frames//2)
    pcm=array('h',(round(max(-.98,min(.98,x*intensity/100*min(1,(i+1)/ramp,(frames-i)/ramp)))*32767) for i,x in enumerate(out)))
    if not any(pcm):raise ValueError('silent note')
    if struct.pack('=H',1)!=b'\x01\x00':pcm.byteswap()
    return pcm.tobytes(),measured


def note_wave(wav,midi,intensity,frames,check=lambda:None):
    pcm,measured=fit_note(wav,midi,intensity,frames,check);buf=io.BytesIO()
    with wave.open(buf,'wb') as f:f.setparams((1,2,RATE,0,'NONE',''));f.writeframes(pcm)
    return buf.getvalue(),measured


def dispatch(raw):
    # Only the AVS-owned per-note work directory is supplied by the Dart caller.
    # No network, downloaded Python, or arbitrary user script is evaluated.
    try:
        req=json.loads(raw)
        if set(req)!={'op','directory','midi','intensity','frames'} or req['op']!='aivis_score_note':raise ValueError('unknown operation')
        root=pathlib.Path(req['directory'])
        if not root.is_absolute() or not root.name.startswith('avs-aivis-note-') or root.is_symlink() or not root.is_dir():raise ValueError('invalid work directory')
        src=root/'source.wav';dest=root/'note.wav'
        if src.is_symlink() or not src.is_file() or not 44<=src.stat().st_size<=4*1024*1024:raise ValueError('source size')
        data,measured=note_wave(src.read_bytes(),req['midi'],req['intensity'],req['frames'])
        with dest.open('xb') as f:f.write(data)
        return json.dumps({'ok':True,'recipe':{'frames':req['frames'],'measuredMidi':measured}},allow_nan=False)
    except Exception as e:return json.dumps({'ok':False,'error':str(e)[:1000]})
