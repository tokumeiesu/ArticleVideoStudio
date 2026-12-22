"""Legacy worker's real native state capture, fresh-process restoration and sample offsets."""
import pathlib, subprocess, tempfile, struct, sys, json
ROOT=pathlib.Path(__file__).resolve().parents[1]
WORKER=ROOT/'Flutter/assets/daw_runtime/Daw367/plugin.py'

def packet(samples,events):
    return struct.pack('<I',len(events))+struct.pack('<512f',*samples)+b''.join(struct.pack('<IId',*e) for e in events)

def native():
    with tempfile.TemporaryDirectory() as td:
        root=pathlib.Path(td);lib=root/'state.clap'
        subprocess.run(['cc','-shared','-fPIC','-O2',str(ROOT/'Tests/legacy_daw_worker/test_automation380.c'),'-o',str(lib)],check=True)
        cmd=[sys.executable,'-I','-B',str(WORKER),'--live-params390',str(lib),'test.avs.automation']
        samples=[.5,-.25]*256
        request=bytes(4)+packet(samples,[(0,42,.25),(64,42,.5),(192,42,.75)])+struct.pack('<I',0xffffffff)
        p=subprocess.run(cmd,input=request,capture_output=True,check=True,timeout=30)
        assert p.stdout[:8]==b'AVS389OK' and struct.unpack_from('<iI',p.stdout,8)==(0,1)
        values=struct.unpack_from('<512f',p.stdout,16)
        assert values==tuple(v*g for i in range(256) for v in [.5,-.25] for g in [.25 if i<64 else .5 if i<192 else .75])
        size=struct.unpack_from('<I',p.stdout,2064)[0];state=p.stdout[2068:];assert len(state)==size==4 and struct.unpack('<f',state)==(.75,)
        restore=root/'restore.bin';restore.write_bytes(state)
        out=subprocess.run([sys.executable,'-I','-B',str(WORKER),'--params-state201',str(lib),'test.avs.automation',str(restore)],capture_output=True,check=True,timeout=30)
        assert json.loads(out.stdout)[0]['value']==.75
        p=subprocess.run(cmd,input=struct.pack('<I',size)+state+packet(samples,[]),capture_output=True,check=True,timeout=30)
        assert struct.unpack_from('<512f',p.stdout,16)==tuple(v*.75 for v in samples)
        for bad in (struct.pack('<I',1048577),struct.pack('<I',4)+b'\x00',struct.pack('<I',4)+struct.pack('<f',2)):
            p=subprocess.run(cmd,input=bad,capture_output=True,timeout=30);assert p.returncode!=0 and not p.stdout.startswith(b'AVS389OK')
        print('[PASS] real CLAP state capture/restore, restored metadata, sample-offset events and malformed state rejection')
if __name__=='__main__':native()
