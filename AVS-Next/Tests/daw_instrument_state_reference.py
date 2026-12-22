"""Real 399 worker with optional CLAP instrument state extension.
No Dart/Flutter or device required. Two fresh processes must play the same preset.
"""
import pathlib, struct, subprocess, sys, tempfile, base64, json
ROOT=pathlib.Path(__file__).resolve().parents[1]
WORKER=ROOT/'Flutter/assets/daw_runtime/Daw367/plugin.py'

def native():
    with tempfile.TemporaryDirectory() as td:
        lib=pathlib.Path(td)/'stateful.clap'
        subprocess.run(['cc','-shared','-fPIC','-O2','-DAVS_TEST_INSTRUMENT_STATE',str(ROOT/'Tests/legacy_daw_worker/test_instrument376.c'),'-o',str(lib)],check=True)
        cmd=[sys.executable,'-I','-B',str(WORKER),'--live-instrument399',str(lib),'test.avs.instrument']
        capture=struct.pack('<I',0xffffffff)
        note=struct.pack('<I',2)+bytes([0,60,127,17,0,60,0,199])
        def run(state):
            return subprocess.run(cmd,input=struct.pack('<I',len(state))+state+capture+note,capture_output=True,check=True,timeout=30).stdout
        initial=run(b'');assert initial[:8]==b'AVS399OK' and struct.unpack_from('<iI',initial,8)==(0,1)
        assert initial[16:24]==struct.pack('<If',4,1.)
        for gain in [0.,.125,.5,.75,1.]:
            state=struct.pack('<f',gain);a=run(state)
            assert a[16:24]==struct.pack('<I',4)+state
            saved=json.loads(json.dumps({'state':base64.b64encode(a[20:24]).decode()}))
            b=run(base64.b64decode(saved['state'],validate=True));assert a==b
            pcm=struct.unpack_from('<512f',b,24)
            assert len(b)==24+2048
            for i in range(256):assert all(abs(v-(.2*gain if 17<=i<199 else 0.))<1e-6 for v in pcm[i*2:i*2+2])
        for bad in (struct.pack('<I',1048577),struct.pack('<I',4)+b'\x00',struct.pack('<If',4,2.)):
            p=subprocess.run(cmd,input=bad,capture_output=True,timeout=30);assert p.returncode!=0 and not p.stdout.startswith(b'AVS399OK')
        print('Native instrument state: five preset amplitudes, fresh-process exact PCM, malformed state rejection')
if __name__=='__main__':
    if '--native' in sys.argv:native()
