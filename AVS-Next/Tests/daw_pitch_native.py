"""Run: python -B test_pitch.py /absolute/path/to/approved/RubberBand-R3-library"""
import array, math, pathlib, sys, tempfile, wave
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/'Flutter/assets/daw_runtime/Daw364'))
from pitch import run

def read(p):
    with wave.open(str(p),'rb') as w:
        params=w.getparams(); x=array.array('h'); x.frombytes(w.readframes(w.getnframes())); return params,x

def main(lib):
    with tempfile.TemporaryDirectory() as tmp:
        p=pathlib.Path(tmp); source=p/'source.wav'; rate=48000
        with wave.open(str(source),'wb') as w:
            w.setparams((1,2,rate,0,'NONE','')); w.writeframes(array.array('h',(int(10000*math.sin(2*math.pi*440*i/rate)) for i in range(rate))).tobytes())
        orig=source.read_bytes(); params,x=read(source)
        out=p/'up.wav'; run(source,out,[dict(start=.15,end=.85,pitch=3,formant=0)],lib)
        q,y=read(out); assert params==q and x[:7200]==y[:7200] and x[40800:]==y[40800:] and source.read_bytes()==orig
        seg=y[14400:33600]; hz=sum(a<=0<b for a,b in zip(seg,seg[1:]))/.4; assert abs(hz-440*2**(.25))<5, hz
        print(f'PASS: pitch 440 Hz -> {hz:.1f} Hz; duration and exterior unchanged')
        neutral=p/'neutral.wav'; run(source,neutral,[dict(start=.15,end=.85,pitch=0,formant=0)],lib); assert read(neutral)[1]==x
        print('PASS: neutral setting preserves PCM exactly')
        # harmonic-rich voice-like test: change only spectral envelope, not intended F0.
        voice=p/'voice.wav';
        with wave.open(str(voice),'wb') as w:
            w.setparams((1,2,rate,0,'NONE','')); w.writeframes(array.array('h',(int(1500*sum(math.exp(-((k*150-900)/320)**2)*math.sin(2*math.pi*k*150*i/rate) for k in range(1,15))) for i in range(rate))).tobytes())
        low=p/'formantlow.wav'; high=p/'formanthigh.wav'; run(voice,low,[dict(start=0,end=1,pitch=0,formant=-4)],lib); run(voice,high,[dict(start=0,end=1,pitch=0,formant=4)],lib)
        q,l=read(low); z,h=read(high); assert q==z and l!=h
        def centroid(v):
            a=14400; n=4800; power=[]
            for k in range(1,24):
                f=k*150; re=sum(v[a+i]*math.cos(2*math.pi*f*i/rate) for i in range(n)); im=sum(v[a+i]*math.sin(2*math.pi*f*i/rate) for i in range(n)); power.append((f,re*re+im*im))
            return sum(f*p for f,p in power)/sum(p for f,p in power)
        c1,c2=centroid(l),centroid(h); assert c2>c1,(c1,c2)
        print(f'PASS: independent formant changes spectral centroid ({c1:.0f} -> {c2:.0f} Hz); duration unchanged')
        try: run(source,p/'invalid.wav',[dict(start=.1,end=.7,pitch=0,formant=0),dict(start=.6,end=.8,pitch=1,formant=0)],lib)
        except ValueError: pass
        else: raise AssertionError('overlapping regions accepted')
        assert not (p/'invalid.wav').exists(); print('PASS: overlap rejected without writing output')
if __name__=='__main__':main(pathlib.Path(sys.argv[1]))
