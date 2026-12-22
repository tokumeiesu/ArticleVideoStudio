"""Real legacy worker: interactive input is delivered one block at a time.
A future key press cannot be compensated by pre-rendering. Preserve its reported
latency and the off event; do not trim already queued keyboard audio.
"""
import pathlib,struct,subprocess,sys,tempfile
from daw_live_instrument_reference import packet,WORKER,ROOT

def exact(stream,n):
    out=b''
    while len(out)<n:
        chunk=stream.read(n-len(out))
        if not chunk: raise RuntimeError('worker EOF')
        out+=chunk
    return out

def native():
    with tempfile.TemporaryDirectory() as td:
        for delay in (0,17,273,48000):
            lib=pathlib.Path(td)/'instrument.clap'
            subprocess.run(['cc','-shared','-fPIC','-O2',*([f'-DAVS_TEST_INSTRUMENT_DELAY={delay}'] if delay else []),str(ROOT/'Tests/legacy_daw_worker/test_instrument376.c'),'-o',str(lib)],check=True)
            cmd=[sys.executable,'-I','-B',str(WORKER),'--live-instrument399',str(lib),'test.avs.instrument']
            with subprocess.Popen(cmd,stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE) as proc:
                try:
                    proc.stdin.write(bytes(4));proc.stdin.flush()
                    assert exact(proc.stdout,16)==b'AVS399OK'+struct.pack('<iI',delay,0)
                    frames=256*((delay+1280+255)//256)
                    for block in range(frames//256):
                        # The press is issued only after two silent worker blocks.
                        events=([(0,60,100,0),(0,67,100,0)] if block==2 else [(0,60,0,0)] if block==3 else [(0,67,0,0)] if block==4 else [])
                        # Fixture amplitude uses velocity/127; use full velocity for exact oracle.
                        events=[(c,k,127 if v else 0,o) for c,k,v,o in events]
                        proc.stdin.write(packet(events));proc.stdin.flush()
                        pcm=struct.unpack('<512f',exact(proc.stdout,2048))
                        for i in range(256):
                            t=block*256+i-delay
                            expected=.2*int(512<=t<768)+.2*int(512<=t<1024)
                            assert abs(pcm[i*2]-expected)<1e-6 and abs(pcm[i*2+1]-expected)<1e-6,(delay,t)
                    proc.stdin.close();assert proc.wait(timeout=5)==0
                finally:
                    if proc.poll() is None:proc.kill();proc.wait()
        print('[PASS] 4 real CLAP interactive worker sessions: 0/17/273/48000 frames, causal onset, polyphonic release, no future input')
if __name__=='__main__':native()
