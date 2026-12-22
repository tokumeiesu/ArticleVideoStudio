"""Native Foundation delay fixture + independent staged graph oracle; not Flutter/Rust execution."""
import pathlib, subprocess, tempfile, struct, sys
from daw_live_effect_reference import packet, WORKER, ROOT

def native():
    with tempfile.TemporaryDirectory() as td:
        root=pathlib.Path(td)
        def build(delay):
            c=root/f'delay{delay}.c'; lib=root/f'delay{delay}.clap'
            src=(ROOT/'Tests/legacy_daw_worker/test_latency388.c').read_text()
            c.write_text(src.replace('[17]',f'[{delay}]').replace('return 17;',f'return {delay};').replace('%17',f'%{delay}'))
            subprocess.run(['cc','-shared','-fPIC','-O2',str(c),'-o',str(lib)],check=True)
            return lib
        delays=[17,273,48000]; libs={d:build(d) for d in delays}
        def aligned(x,d):
            n=len(x)//2; data=struct.pack(f'<{len(x)}f',*x)
            packets=bytes(4)+b''.join(packet(data[at*8:(at+256)*8],{}) for at in range(0,n+d,256))
            res=subprocess.run([sys.executable,'-I','-B',str(WORKER),'--live-params390',str(libs[d]),'test.avs.delay'],input=packets,capture_output=True,check=True,timeout=30)
            assert res.stdout[:8]==b'AVS389OK' and struct.unpack_from('<i',res.stdout,8)[0]==d
            assert len(res.stdout)==16+2048*((n+d+255)//256)
            wet=struct.unpack_from(f'<{2*n}f',res.stdout,16+8*d)
            assert wet==tuple(x)
            return wet
        cases=0
        for n in [1,255,256,257,1000,2049]:
            a=[(.125 if i%17==0 or i==n-1 else 0.) for i in range(n) for _ in range(2)]
            b=[(-.0625 if i%23==0 else 0.) for i in range(n) for _ in range(2)]
            # Intentional return tap stays at 480/960; no PDC removal of musical delay.
            ret=[sum(a[(i-d)*2+c]*g for d,g in ((480,.5),(960,.25)) if i>=d) for i in range(n) for c in range(2)]
            ret_wet=aligned(ret,17)
            child=aligned([x+y*.5 for x,y in zip(a,ret_wet)],273)
            parent=aligned([x*.5+y for x,y in zip(child,b)],48000)
            # MAIN receives aligned parallel paths, including direct dry signal.
            master=[x*.5+y*.25 for x,y in zip(parent,a)]
            expected=[((x+y*.5)*.5+z)*.5+x*.25 for x,y,z in zip(a,ret,b)]
            assert master==expected and len(master)==2*n
            cases+=1
        print(f'[PASS] {cases} native CLAP nested RETURN/BUS PDC graphs, 18 real workers, 17/273/48000-frame delays, dry path, intentional taps and final sample')
if __name__=='__main__':native()
