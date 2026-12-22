"""Translation of StudioMusicPitch354.Analyze / StudioDaw357.PitchScore.
50ms mono autocorrelation windows; no polyphonic source separation.
"""
import json, math, sys, wave
import numpy as np

def analyze(path):
    with wave.open(str(path),'rb') as w:
        n=w.getnframes(); c=w.getnchannels()
        if w.getframerate()!=48000 or w.getsampwidth()!=2 or c not in (1,2) or not 0<n<=60*48000: raise ValueError('48k PCM16 mono/stereo <=60s required')
        raw=np.frombuffer(w.readframes(n),dtype='<i2')
    if raw.size!=n*c: raise ValueError('truncated PCM')
    mono=raw[:(n//6)*6*c].astype(np.float64).reshape(-1,6*c).mean(axis=1)/32768
    frames=[]; corr=np.zeros(135)
    for start in range(0,len(mono)-533,400):
        x=mono[start:start+400]; mean=x.mean(); x=x-mean; power=float(x@x)
        if power/400<.00001: continue
        for lag in range(10,135):
            y=mono[start+lag:start+lag+400]-mean; corr[lag]=(x@y)/math.sqrt(max(1e-18,power*float(y@y)))
        peaks=[k for k in range(11,134) if corr[k]>=corr[k-1] and corr[k]>=corr[k+1]]
        peak=max((corr[k] for k in peaks),default=0.)
        if peak<.72: continue
        best=next(k for k in peaks if corr[k]>=peak*.92)
        a,b,c=corr[best-1:best+2]; den=a-2*b+c; offset=0 if abs(den)<1e-9 else max(-.5,min(.5,.5*(a-c)/den))
        frames.append(((start+200)/8000,69+12*math.log2(8000/(best+offset)/440),float(b)))
    notes=[]; i=0
    while i<len(frames):
        j=i+1; pitch=max(0,min(127,round(frames[i][1])))
        while j<len(frames) and frames[j][0]-frames[j-1][0]<=.076 and round(frames[j][1])==pitch: j+=1
        start=max(0,round((frames[i][0]-.025)*960)/960,notes[-1]['end'] if notes else 0); end=min(n/48000,round((frames[j-1][0]+.025)*960)/960)
        if end>start: notes.append(dict(start=start,end=end,note=pitch,confidence=sum(f[2] for f in frames[i:j])/(j-i)))
        i=j
    return {'duration':n/48000,'notes':notes}
if __name__=='__main__':
    with open(sys.argv[2],'x',encoding='utf8') as out: json.dump(analyze(sys.argv[1]),out,allow_nan=False)
