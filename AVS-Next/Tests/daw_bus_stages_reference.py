"""Real CLAP fixture + independent staged graph; not execution of AVS Rust/Dart."""
import pathlib, subprocess, tempfile, struct, sys, math
from daw_live_effect_reference import packet, WORKER, ROOT

def native():
    with tempfile.TemporaryDirectory() as td:
        lib=pathlib.Path(td)/'gain.clap'
        subprocess.run(['cc','-shared','-fPIC','-O2',str(ROOT/'Tests/legacy_daw_worker/test_automation380.c'),'-o',str(lib)],check=True)
        cmd=[sys.executable,'-I','-B',str(WORKER),'--live-params390',str(lib),'test.avs.automation']
        def process(samples,gain):
            blocks=[samples[i:i+512] for i in range(0,len(samples),512)]
            data=bytes(4)+b''.join(packet(struct.pack(f'<{len(b)}f',*b),{42:gain} if i==0 else {}) for i,b in enumerate(blocks))
            res=subprocess.run(cmd,input=data,capture_output=True,check=True,timeout=30)
            assert res.stdout[:8]==b'AVS389OK' and struct.unpack_from('<i',res.stdout,8)[0]==0
            assert len(res.stdout)==16+2048*len(blocks)
            return [v for i,b in enumerate(blocks) for v in struct.unpack_from(f'<{len(b)}f',res.stdout,16+i*2048)]
        n=1000
        # Two lanes, return taps at 480/960, return -> child -> parent -> MAIN.
        a=[.125,-.0625]*n;b=[.0625,.125]*n
        ret=[sum(a[(i-d)*2+c]*.5*w+b[(i-d)*2+c]*.25*w for d,w in ((480,.45),(960,.30)) if i>=d) for i in range(n) for c in range(2)]
        wet=process(ret,.5)
        child=process([x+y+z*.8 for x,y,z in zip(a,b,wet)],.5)
        parent=process([x*.5 for x in child],.25)
        main=[x*.25 for x in parent]
        expected=[(x+y+z*.5*.8)*.5*.5*.25*.25 for x,y,z in zip(a,b,ret)]
        assert len(main)==n*2 and all(math.isclose(x,y,abs_tol=1e-7) for x,y in zip(main,expected))
        assert main[:2]==[.0029296875,.0009765625]
        print('[PASS] three real CLAP stage instances: 1000 stereo frames, return -> child -> parent, partial final block, output matches independent reference')
if __name__=='__main__':native()
