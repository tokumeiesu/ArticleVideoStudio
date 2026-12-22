"""Native test of the exact 399 protocol used by the Next instrument audition.
No Flutter/SoLoud device is involved. Run with --native for C/NumPy execution.
"""
import pathlib, struct, subprocess, sys, tempfile
ROOT=pathlib.Path(__file__).resolve().parents[1]
WORKER=ROOT/'Flutter/assets/daw_runtime/Daw367/plugin.py'

def packet(events):
    return struct.pack('<I',len(events))+b''.join(bytes(e) for e in events)

def native():
    with tempfile.TemporaryDirectory() as td:
        lib=pathlib.Path(td)/'instrument.clap'
        subprocess.run(['cc','-shared','-fPIC','-O2',str(ROOT/'Tests/legacy_daw_worker/test_instrument376.c'),'-o',str(lib)],check=True)
        cmd=[sys.executable,'-I','-B',str(WORKER),'--live-instrument399',str(lib),'test.avs.instrument']
        blocks=[[(0,60,127,30),(0,67,127,200)],[(0,60,0,44),(0,67,0,245)],[]]
        p=subprocess.run(cmd,input=bytes(4)+b''.join(packet(b) for b in blocks),capture_output=True,check=True,timeout=30)
        assert p.stdout[:8]==b'AVS399OK' and struct.unpack_from('<iI',p.stdout,8)==(0,0)
        assert len(p.stdout)==16+2048*3
        pcm=struct.unpack_from('<1536f',p.stdout,16)
        for i in range(768):
            want=0.2*int(30<=i<300)+0.2*int(200<=i<501)
            assert all(abs(x-want)<1e-6 for x in pcm[i*2:i*2+2]),(i,want,pcm[i*2:i*2+2])
        for bad in (struct.pack('<I',4609),packet([(16,60,127,0)]),packet([(0,128,127,0)]),struct.pack('<I',1)+b'\x00'):
            p=subprocess.run(cmd,input=bytes(4)+bad,capture_output=True,timeout=30)
            assert p.returncode!=0 and p.stdout[:8]==b'AVS399OK'
        print('[PASS] real CLAP 399 handshake, 3 continuous blocks, offset polyphony/release and invalid packet rejection')
if __name__=='__main__':
    assert packet([(0,60,100,17),(1,67,0,255)])==bytes([2,0,0,0,0,60,100,17,1,67,0,255])
    if '--native' in sys.argv:native()
