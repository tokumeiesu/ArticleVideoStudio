"""Independent block placement checks; --native drives the actual legacy CLAP worker."""
import pathlib, subprocess, sys, tempfile, struct, random
ROOT=pathlib.Path(__file__).resolve().parents[1]
from daw_live_instrument_reference import packet

def place(begin,end,frames,parts,render):
    cursor=local=0;offset=256;block=b'';out=bytearray()
    for size in parts:
        chunk=bytearray(size*8);lo=max(cursor,begin);hi=min(cursor+size,end)
        if lo<hi:
            assert lo-begin==local
            while lo<hi:
                if offset==256:
                    block=render(local);assert len(block)==2048;offset=0
                n=min(hi-lo,256-offset)
                chunk[(lo-cursor)*8:(lo-cursor+n)*8]=block[offset*8:(offset+n)*8]
                lo+=n;offset+=n;local+=n
        out.extend(chunk);cursor+=size
    assert cursor==frames
    return out

def ref(f):
    return b''.join(struct.pack('<ff',*((.2*int(30<=i<300)+.2*int(200<=i<501),)*2)) for i in range(f,f+256))

def check():
    r=random.Random(219)
    for _ in range(120):
        begin=r.randrange(0,2049);end=begin+r.randrange(1,1800);frames=end+r.randrange(0,900);parts=[];left=frames
        while left:
            n=min(left,r.randrange(1,1025));parts.append(n);left-=n
        out=place(begin,end,frames,parts,ref)
        for i in range(frames):
            t=i-begin;value=(.2*int(30<=t<300)+.2*int(200<=t<501)) if begin<=i<end else 0
            assert abs(struct.unpack_from('<f',out,i*8)[0]-value)<1e-6
    print('[PASS] 120 independent live instrument clip offset / partial block / silence cases')

def native():
    with tempfile.TemporaryDirectory() as d:
        lib=pathlib.Path(d)/'instrument.clap'
        subprocess.run(['cc','-shared','-fPIC','-O2',str(ROOT/'Tests/legacy_daw_worker/test_instrument376.c'),'-o',str(lib)],check=True)
        worker=ROOT/'Flutter/assets/daw_runtime/Daw367/plugin.py'
        events=[[(0,60,127,30),(0,67,127,200)],[(0,60,0,44),(0,67,0,245)],[]]
        p=subprocess.run([sys.executable,'-I','-B',str(worker),'--live-instrument399',str(lib),'test.avs.instrument'],input=bytes(4)+b''.join(packet(e) for e in events),capture_output=True,check=True,timeout=30)
        assert p.stdout[:8]==b'AVS399OK' and struct.unpack_from('<iI',p.stdout,8)==(0,0)
        assert len(p.stdout)==16+3*2048
        wet=place(137,807,1000,[127,91,256,3,277,246],lambda local:p.stdout[16+local*8:16+local*8+2048])
        for i in range(1000):
            wanted=ref((i-137)//256*256)[(i-137)%256*8:((i-137)%256+1)*8] if 137<=i<807 else bytes(8)
            assert wet[i*8:i*8+8]==wanted,(i,wet[i*8:i*8+8],wanted)
        print('[PASS] real CLAP notes -> arbitrary clip position (137 frames), 1000-frame stereo timeline reference')
if __name__=='__main__':
    check()
    if '--native' in sys.argv:native()
