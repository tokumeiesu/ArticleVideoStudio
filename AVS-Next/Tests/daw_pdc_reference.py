"""Independent exact sample alignment and real legacy CLAP IPC with fixed delay.
Not a Dart or Rust execution test."""
import pathlib, struct, subprocess, sys, tempfile
from daw_live_effect_reference import packet, WORKER, ROOT

def spans(frames,latency):
    for offset in range(0,frames+latency,256):
        lo=max(offset,latency);hi=min(offset+256,latency+frames)
        if hi>lo:yield offset,lo-offset,hi-lo

def reference():
    count=0
    for n in (1,17,255,256,257,4801,48000,1440000):
        for delay in (0,1,17,255,256,273,48000):
            cursor=0
            for offset,skip,take in spans(n,delay):
                assert offset+skip-delay==cursor and 0<=skip<256 and 0<take<=256-skip
                cursor+=take
            assert cursor==n;count+=1
    print(f'[PASS] PDC sample selection: {count} exact range/boundary cases (independent)')

def native():
    with tempfile.TemporaryDirectory() as td:
        root=pathlib.Path(td)
        base=(ROOT/'Tests/legacy_daw_worker/test_automation380.c').read_text()
        # Reuse existing native parameter fixture, add real stereo ring and latency extension.
        base=base.replace('static float gain=1;', 'static float gain=1;static float ring[DELAY*2];static unsigned cursor=0;')
        base=base.replace('gain=1;return true;', 'gain=1;memset(ring,0,sizeof ring);cursor=0;return true;')
        base=base.replace('static const void* ext(', 'static uint32_t latency(const Plugin*p){return DELAY;}\nstatic const struct {uint32_t(*get)(const Plugin*);} latency_ext={latency};\nstatic const void* ext(')
        base=base.replace('if(!strcmp(id,"clap.state"))', 'if(!strcmp(id,"clap.latency"))return &latency_ext;if(!strcmp(id,"clap.state"))')
        base=base.replace('for(unsigned ch=0;ch<2;ch++)x->outputs[0].data32[ch][i]=x->inputs[0].data32[ch][i]*gain;', 'for(unsigned ch=0;ch<2;ch++){unsigned at=cursor*2+ch;x->outputs[0].data32[ch][i]=ring[at];ring[at]=x->inputs[0].data32[ch][i]*gain;}cursor=(cursor+1)%DELAY;')
        src=root/'delay.c';src.write_text(base)
        n=481;raw=struct.pack(f'<{2*n}f',*[v for i in range(n) for v in ((i%19-9)/32,(i%13-6)/32)])
        def stage(data,delay,gain):
            lib=root/f'delay{delay}.clap';subprocess.run(['cc','-shared','-fPIC','-O2',f'-DDELAY={delay}',str(src),'-o',str(lib)],check=True)
            requests=[]
            for offset in range(0,n+delay,256):requests.append(packet(data[offset*8:(offset+256)*8],{42:gain} if offset==0 else {}))
            p=subprocess.run([sys.executable,'-I','-B',str(WORKER),'--live-params390',str(lib),'test.avs.automation'],input=bytes(4)+b''.join(requests),capture_output=True,timeout=30,check=True)
            assert p.stdout[:8]==b'AVS389OK' and struct.unpack_from('<i',p.stdout,8)[0]==delay
            output=p.stdout[16:];assert len(output)==len(requests)*2048 and output[:delay*8]==bytes(delay*8)
            aligned=b''.join(output[offset*8+skip*8:offset*8+(skip+take)*8] for offset,skip,take in spans(n,delay))
            assert len(aligned)==n*8
            assert struct.unpack(f'<{n*2}f',aligned)==tuple(x*gain for x in struct.unpack(f'<{n*2}f',data))
            return aligned
        a=stage(raw,273,.5);b=stage(a,511,.5);c=stage(raw,17,.25)
        assert b==c
        # A parallel dry lane and send receive aligned values before mixing.
        dry=struct.unpack(f'<{2*n}f',raw);wet=struct.unpack(f'<{2*n}f',b)
        mixed=struct.pack(f'<{2*n}f',*(x+y*.5 for x,y in zip(dry,wet)))
        stage(mixed,256,.5)
        print('[PASS] native legacy CLAP IPC: 273+511 serial, 17 parallel, 256 MAIN, 481 exact stereo frames (reference)')
if __name__=='__main__':
    reference()
    if '--native' in sys.argv:native()
