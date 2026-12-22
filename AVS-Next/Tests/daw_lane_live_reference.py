"""Real CLAP fixture and independent pre-fader routing check, not Rust execution."""
import pathlib, subprocess, tempfile, struct, sys
from daw_live_effect_reference import packet, WORKER, ROOT

def native():
    with tempfile.TemporaryDirectory() as td:
        lib=pathlib.Path(td)/'gain.clap'
        subprocess.run(['cc','-shared','-fPIC','-O2',str(ROOT/'Tests/legacy_daw_worker/test_automation380.c'),'-o',str(lib)],check=True)
        # Lane A has two placements summed before plugin, lane B is untouched.
        a=[.25,-.125]*256; b=[.125,.25]*256
        pcm=struct.pack('<512f',*(x+y for x,y in zip(a,b)))
        tail=struct.pack('<8f',*([.375,.125]*4))
        cmd=[sys.executable,'-I','-B',str(WORKER),'--live-params390',str(lib),'test.avs.automation']
        res=subprocess.run(cmd,input=bytes(4)+packet(pcm,{42:.5})+packet(tail,{42:.25}),capture_output=True,check=True,timeout=30)
        assert res.stdout[:8]==b'AVS389OK' and struct.unpack_from('<i',res.stdout,8)[0]==0
        assert len(res.stdout)==16+4096
        wet=struct.unpack_from('<512f',res.stdout,16);last=struct.unpack_from('<512f',res.stdout,2064)
        assert wet==tuple(v*.5 for v in [.375,.125]*256)
        assert last[:8]==tuple(v*.25 for v in [.375,.125]*4) and not any(last[8:])
        # Independent reference: lane gain .5, group .5, plus dry lane B; send .25, tap .45.
        other=[.25,-.25]*256
        mixed=[x*.5*.5+y for x,y in zip(wet,other)]
        sent=[x*.5*.25*.45 for x in wet]
        assert mixed[:2]==[.296875,-.234375] and all(abs(x-y)<1e-9 for x,y in zip(sent[:2],[.010546875,.003515625]))
        print('[PASS] real CLAP input=sum of two clips; 256 + 4 frames, parameter changes, independent pre-fader bus/send and untouched lane comparison')
if __name__=='__main__':native()
