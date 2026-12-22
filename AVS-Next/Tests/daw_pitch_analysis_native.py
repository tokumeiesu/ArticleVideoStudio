"""Run with NumPy available. Real translated F0 analysis on PCM, not a mock."""
import pathlib,sys,tempfile,wave,math,array
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/'Flutter/assets/daw_runtime/Daw364'))
from analysis import analyze
with tempfile.TemporaryDirectory() as tmp:
    p=pathlib.Path(tmp)/'signal.wav'; rate=48000
    def write(samples,channels=1):
        with wave.open(str(p),'wb') as w:
            w.setparams((channels,2,rate,0,'NONE','')); data=array.array('h',samples)
            if sys.byteorder!='little': data.byteswap()
            w.writeframes(data.tobytes())
    write([int(10000*math.sin(2*math.pi*440*i/rate)) for i in range(rate)])
    r=analyze(p);assert r['duration']==1 and len(r['notes'])==1 and r['notes'][0]['note']==69 and r['notes'][0]['end']>.85,r
    write([0]*rate);assert analyze(p)['notes']==[]
    # Two notes separated by an unvoiced rest, both channels agree.
    xs=[int(10000*math.sin(2*math.pi*(440 if i<rate//2 else 523.251)*i/rate)) if i<rate//2 or i>=rate else 0 for i in range(rate*3//2)]
    write([x for x in xs for _ in range(2)],2);r=analyze(p);assert [n['note'] for n in r['notes']]==[69,72],r
    assert r['notes'][1]['start']-r['notes'][0]['end']>.3,r
    print('PASS: actual F0 analysis: A4, C5, silent input, stereo and separated regions')
