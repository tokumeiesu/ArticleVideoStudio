"""Native CLAP chain/instance regression; not Rust/Dart execution."""
import pathlib, subprocess, tempfile, struct, sys
from daw_live_effect_reference import packet, WORKER, ROOT

def native():
    with tempfile.TemporaryDirectory() as td:
        lib=pathlib.Path(td)/'gain.clap'
        subprocess.run(['cc','-shared','-fPIC','-O2',str(ROOT/'Tests/legacy_daw_worker/test_automation380.c'),'-o',str(lib)],check=True)
        cmd=[sys.executable,'-I','-B',str(WORKER),'--live-params390',str(lib),'test.avs.automation']
        def run(blocks,gains):
            req=bytes(4)+b''.join(packet(b,g) for b,g in zip(blocks,gains))
            p=subprocess.run(cmd,input=req,capture_output=True,timeout=30,check=True)
            assert p.stdout[:8]==b'AVS389OK' and struct.unpack_from('<i',p.stdout,8)[0]==0
            assert len(p.stdout)==16+2048*len(blocks)
            return [p.stdout[16+i*2048:16+i*2048+len(b)] for i,b in enumerate(blocks)]
        a=[struct.pack('<512f',*([.5,-.25]*256)),struct.pack('<10f',*([.5,-.25]*5))]
        b=[struct.pack('<512f',*([-.25,.5]*256)),struct.pack('<10f',*([-.25,.5]*5))]
        a1=run(a,[{42:.5},{}]);a2=run(a1,[{42:.25},{42:.5}]);b1=run(b,[{42:.75},{}]);
        for i,(aw,bw) in enumerate(zip(a2,b1)):
            n=len(aw)//4;va=struct.unpack(f'<{n}f',aw);vb=struct.unpack(f'<{n}f',bw)
            ga=[.125,.25][i];assert va==tuple(x*ga for x in [.5,-.25]*(n//2));assert vb==tuple(x*.75 for x in [-.25,.5]*(n//2))
            mixed=[x*.5+y for x,y in zip(va,vb)]
            assert mixed[:2]==[.5*ga*.5-.1875,-.25*ga*.5+.375]
        print('[PASS] 3 real CLAP instances, 2 lanes, ordered 2-stage chain, isolated parameter retention, partial tail and reference mix')
if __name__=='__main__':native()
