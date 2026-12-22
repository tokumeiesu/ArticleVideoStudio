"""Independent mixed-lane placement and native multi-instance reference."""
import pathlib,random,struct,sys,subprocess,tempfile,concurrent.futures
from daw_timeline_instrument_reference import place
from daw_live_instrument_reference import packet
ROOT=pathlib.Path(__file__).resolve().parents[1]
def sum_lane(dry,*wet):
    n=len(dry)//4
    rows=[struct.unpack(f'<{n}f',b) for b in (dry,*wet)]
    return struct.pack(f'<{n}f',*(max(-1,min(1,sum(v))) for v in zip(*rows)))
def pcm(n,l,r):return struct.pack('<ff',l,r)*n
def reference():
    rnd=random.Random(220)
    for _ in range(100):
        frames=rnd.randrange(1,4097);parts=[];left=frames
        while left:
            n=min(left,rnd.randrange(1,1025));parts.append(n);left-=n
        clips=[(rnd.randrange(frames),rnd.randrange(1,4097),rnd.uniform(-.7,.7),rnd.uniform(-.7,.7)) for _ in range(rnd.randrange(1,9))]
        dry=pcm(frames,.4,-.3)
        wet=[place(b,b+d,frames,parts,lambda _,l=l,r=r:pcm(256,l,r)) for b,d,l,r in clips]
        actual=sum_lane(dry,*wet)
        for i in range(frames):
            for ch,base in enumerate((.4,-.3)):
                v=max(-1,min(1,base+sum(c[2+ch] for c in clips if c[0]<=i<c[0]+c[1])))
                assert abs(struct.unpack_from('<f',actual,i*8+ch*4)[0]-v)<1e-6
    print('[PASS] 100 mixed stereo lane references, 1–8 placements, overlapping boundaries and single saturation')
def native():
    with tempfile.TemporaryDirectory() as d:
        lib=pathlib.Path(d)/'instrument.clap'
        subprocess.run(['cc','-shared','-fPIC','-O2',str(ROOT/'Tests/legacy_daw_worker/test_instrument376.c'),'-o',str(lib)],check=True)
        cmd=[sys.executable,'-I','-B',str(ROOT/'Flutter/assets/daw_runtime/Daw367/plugin.py'),'--live-instrument399',str(lib),'test.avs.instrument']
        def run(key,offset,end):
            events=[[(0,key,127,offset)],[(0,key,0,end)],[]]
            p=subprocess.run(cmd,input=bytes(4)+b''.join(packet(e) for e in events),capture_output=True,check=True,timeout=30)
            assert p.stdout[:8]==b'AVS399OK' and struct.unpack_from('<iI',p.stdout,8)==(0,0) and len(p.stdout)==16+6144
            return p.stdout[16:]
        with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
            a=pool.submit(run,60,30,44);b=pool.submit(run,67,70,200);a,b=a.result(),b.result()
        parts=[127,91,256,3,277,246]
        aa=place(137,807,1000,parts,lambda i:a[i*8:i*8+2048]);bb=place(201,901,1000,parts,lambda i:b[i*8:i*8+2048])
        mixed=sum_lane(pcm(1000,.1,-.1),aa,bb)
        for i in range(1000):
            v=.2*int(167<=i<437)+.2*int(271<=i<657)
            l,r=struct.unpack_from('<ff',mixed,i*8);assert abs(l-(.1+v))<1e-6 and abs(r-(-.1+v))<1e-6
        print('[PASS] 2 concurrent real CLAP workers, independent notes and mixed dry stereo lane, 1000 frames')
if __name__=='__main__':
    reference()
    if '--native' in sys.argv:native()
