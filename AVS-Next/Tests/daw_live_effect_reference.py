"""Real legacy IPC validation for Next's 256-frame master preview adapter.
Native fixture test is not execution of Dart. Run --native on Linux with cc/NumPy.
"""
import pathlib, sys, tempfile, subprocess, struct, unittest
ROOT=pathlib.Path(__file__).resolve().parents[1]
WORKER=ROOT/'Flutter/assets/daw_runtime/Daw367/plugin.py'

def packet(pcm,changes):
    if len(pcm)>2048 or len(pcm)%8 or len(changes)>128:raise ValueError('block')
    return struct.pack('<I',len(changes))+pcm.ljust(2048,b'\0')+b''.join(struct.pack('<IId',0,k,v) for k,v in changes.items())

class PacketTest(unittest.TestCase):
    def test_packet(self):
        data=packet(struct.pack('<ff',.125,-.5),{42:.25})
        self.assertEqual(len(data),2068)
        self.assertEqual(struct.unpack_from('<I',data), (1,))
        self.assertEqual(struct.unpack_from('<ff',data,4),(.125,-.5))
        self.assertEqual(data[12:2052],bytes(2040))
        self.assertEqual(struct.unpack_from('<IId',data,2052),(0,42,.25))
    def test_reject(self):
        for pcm,events in [(b'1',{}),(bytes(2056),{}),(bytes(8),dict.fromkeys(range(129),0.))]:
            with self.assertRaises(ValueError):packet(pcm,events)

def native():
    with tempfile.TemporaryDirectory() as td:
        root=pathlib.Path(td);lib=root/'gain.clap';src=ROOT/'Tests/legacy_daw_worker/test_automation380.c'
        subprocess.run(['cc','-shared','-fPIC','-O2',str(src),'-o',str(lib)],check=True)
        cmd=[sys.executable,'-I','-B',str(WORKER),'--live-params390',str(lib),'test.avs.automation']
        # One real process, parameter events at successive block boundaries, unchanged gain retained.
        pcm=struct.pack('<512f',*([.5,-.25]*256))
        requests=bytes(4)+packet(pcm,{42:.25})+packet(pcm,{})+packet(pcm,{42:.5})+packet(pcm[:80],{})
        p=subprocess.run(cmd,input=requests,capture_output=True,timeout=30,check=True)
        assert p.stdout[:8]==b'AVS389OK' and struct.unpack_from('<i',p.stdout,8)[0]==0
        assert len(p.stdout)==16+4*2048
        for i,gain in enumerate([.25,.25,.5,.5]):
            values=struct.unpack_from('<512f',p.stdout,16+i*2048);n=20 if i==3 else 512
            assert values[:n]==tuple(x*gain for x in [.5,-.25]*(n//2)) and not any(values[n:])
        # A truncated block must fail, not return a plausible audio buffer.
        p=subprocess.run(cmd,input=bytes(4)+packet(pcm,{42:.25})[:-1],capture_output=True,timeout=30)
        assert p.returncode!=0 and len(p.stdout)==16
        print('[PASS] real native CLAP master-preview protocol: live changes, retention, partial padding, malformed block rejected')
if __name__=='__main__':
    if not unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(PacketTest)).wasSuccessful():sys.exit(1)
    if '--native' in sys.argv:native()
