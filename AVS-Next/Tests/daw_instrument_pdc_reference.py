"""Independent timing oracle and optional real 399 CLAP worker regression."""
import pathlib,struct,subprocess,sys,tempfile,random
from daw_live_instrument_reference import packet
ROOT=pathlib.Path(__file__).resolve().parents[1]

def reference():
    rng=random.Random(232)
    for delay in (0,1,17,255,256,273,511,48000):
        for length in (1,17,255,256,257,670,2051):
            source=[(i+1)/4096 for i in range(length)]
            padded=[0.0]*delay+source+[0.0]*256
            worker_offset=0;ready=[];drop=delay;result=[]
            while len(result)<length:
                n=min(length-len(result),rng.randrange(1,1025))
                while len(ready)<n:
                    block=padded[worker_offset:worker_offset+256];worker_offset+=256
                    skip=min(drop,len(block));drop-=skip;ready.extend(block[skip:])
                result.extend(ready[:n]);del ready[:n]
            assert result==source and worker_offset==((length+delay+255)//256)*256
    print('[PASS] 56 instrument PDC reference cases, arbitrary block sizes and exact tail drain')

def native():
    with tempfile.TemporaryDirectory() as td:
        lib=pathlib.Path(td)/'instrument.clap'
        for delay in (17,273,48000):
            subprocess.run(['cc','-shared','-fPIC','-O2',f'-DAVS_TEST_INSTRUMENT_DELAY={delay}',str(ROOT/'Tests/legacy_daw_worker/test_instrument376.c'),'-o',str(lib)],check=True)
            frames=670; blocks=(frames+delay+255)//256
            events=[[(0,60,127,30),(0,67,127,200)],[(0,60,0,44),(0,67,0,245)]]+[[]]*(blocks-2)
            cmd=[sys.executable,'-I','-B',str(ROOT/'Flutter/assets/daw_runtime/Daw367/plugin.py'),'--live-instrument399',str(lib),'test.avs.instrument']
            p=subprocess.run(cmd,input=bytes(4)+b''.join(packet(e) for e in events),capture_output=True,check=True,timeout=30)
            assert p.stdout[:8]==b'AVS399OK' and struct.unpack_from('<iI',p.stdout,8)==(delay,0)
            assert len(p.stdout)==16+blocks*2048
            assert all(v==0 for v in struct.unpack_from(f'<{delay*2}f',p.stdout,16))
            for i in range(frames):
                l,r=struct.unpack_from('<ff',p.stdout,16+(delay+i)*8)
                want=.2*int(30<=i<300)+.2*int(200<=i<501)
                assert abs(l-want)<1e-6 and abs(r-want)<1e-6,(delay,i,l,r,want)
        print('[PASS] actual legacy CLAP 399 worker: 17 / 273 / 48000 frame delays, polyphony and tail alignment')
if __name__=='__main__':
    reference()
    if '--native' in sys.argv:native()
