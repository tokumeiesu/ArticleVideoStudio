"""Independent instrument -> lane FX -> aligned mix -> MAIN reference.
--native runs actual Foundation CLAP workers, not AVS Dart/Rust integration.
"""
import random,struct,tempfile,subprocess,sys,pathlib
from daw_timeline_instrument_reference import place,ref
from daw_multi_instrument_reference import sum_lane,pcm
from daw_pdc_reference import spans
from daw_live_effect_reference import packet as fx_packet,WORKER,ROOT
from daw_live_instrument_reference import packet as note_packet

def aligned(raw,n,delay):
    return b''.join(raw[offset*8+skip*8:offset*8+(skip+take)*8] for offset,skip,take in spans(n,delay))
def reference():
    rnd=random.Random(221)
    for _ in range(64):
        n=rnd.randrange(1,2049);begin=rnd.randrange(0,n);end=begin+rnd.randrange(1,1500)
        parts=[];left=n
        while left:
            k=min(left,rnd.randrange(1,1025));parts.append(k);left-=k
        calls=[]
        def render(f):calls.append(f);return ref(f)
        wet=place(begin,end,n,parts,render)
        capture=sum_lane(pcm(n,.125,-.25),wet)
        delay=rnd.randrange(0,1024)
        stage=bytes(delay*8)+capture
        stage=stage.ljust(((n+delay+255)//256)*2048,b'\0')
        assert aligned(stage,n,delay)==capture
        assert calls==list(range(0,min(n,end)-begin,256))
    print('[PASS] 64 live instrument capture/partial placement/PDC replay reference cases')

def native():
    with tempfile.TemporaryDirectory() as td:
        d=pathlib.Path(td);inst=d/'instrument.clap';fx=d/'effect.clap'
        subprocess.run(['cc','-shared','-fPIC','-O2',str(ROOT/'Tests/legacy_daw_worker/test_instrument376.c'),'-o',str(inst)],check=True)
        base=(ROOT/'Tests/legacy_daw_worker/test_automation380.c').read_text()
        base=base.replace('static float gain=1;', 'static float gain=1;static float ring[DELAY*2];static unsigned cursor=0;')
        base=base.replace('gain=1;return true;', 'gain=1;memset(ring,0,sizeof ring);cursor=0;return true;')
        base=base.replace('static const void* ext(', 'static uint32_t latency(const Plugin*p){return DELAY;}\nstatic const struct {uint32_t(*get)(const Plugin*);} latency_ext={latency};\nstatic const void* ext(')
        base=base.replace('if(!strcmp(id,"clap.state"))', 'if(!strcmp(id,"clap.latency"))return &latency_ext;if(!strcmp(id,"clap.state"))')
        base=base.replace('for(unsigned ch=0;ch<2;ch++)x->outputs[0].data32[ch][i]=x->inputs[0].data32[ch][i]*gain;', 'for(unsigned ch=0;ch<2;ch++){unsigned at=cursor*2+ch;x->outputs[0].data32[ch][i]=ring[at];ring[at]=x->inputs[0].data32[ch][i]*gain;}cursor=(cursor+1)%DELAY;')
        src=d/'delay.c';src.write_text(base);delay=273
        subprocess.run(['cc','-shared','-fPIC','-O2',f'-DDELAY={delay}',str(src),'-o',str(fx)],check=True)
        n=1000;parts=[127,91,256,3,277,246]
        def instrument(key,begin,on,off):
            events=[[(0,key,127,on)],[(0,key,0,off)],[]]
            p=subprocess.run([sys.executable,'-I','-B',str(WORKER),'--live-instrument399',str(inst),'test.avs.instrument'],input=bytes(4)+b''.join(note_packet(e) for e in events),capture_output=True,timeout=30,check=True)
            assert p.stdout[:8]==b'AVS399OK' and len(p.stdout)==16+6144
            return place(begin,begin+670,n,parts,lambda f:p.stdout[16+f*8:16+f*8+2048])
        raw=sum_lane(pcm(n,.125,-.25),instrument(60,137,30,44),instrument(67,201,70,200))
        def stage(data):
            requests=[fx_packet(data[i*8:(i+256)*8],{42:.5} if i==0 else {}) for i in range(0,n+delay,256)]
            p=subprocess.run([sys.executable,'-I','-B',str(WORKER),'--live-params390',str(fx),'test.avs.automation'],input=bytes(4)+b''.join(requests),capture_output=True,timeout=30,check=True)
            assert p.stdout[:8]==b'AVS389OK' and struct.unpack_from('<i',p.stdout,8)[0]==delay
            return aligned(p.stdout[16:],n,delay)
        wet=stage(raw);mixed=sum_lane(wet,pcm(n,.0625,.125));final=stage(mixed)
        for i in range(n):
            v=.2*int(167<=i<437)+.2*int(271<=i<657)
            l,r=struct.unpack_from('<ff',final,i*8)
            assert abs(l-((.125+v)*.5+.0625)*.5)<1e-6 and abs(r-((-.25+v)*.5+.125)*.5)<1e-6
        print('[PASS] actual 2 CLAP instruments -> mixed dry lane -> 273-sample lane FX -> dry mix -> 273-sample MAIN FX, 1000 aligned stereo frames')
if __name__=='__main__':
    reference()
    if '--native' in sys.argv:native()
