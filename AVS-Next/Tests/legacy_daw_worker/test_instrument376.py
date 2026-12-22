"""Native CLAP note-port fixture: sample offsets, overlap, stereo output, validation."""
import pathlib, subprocess, sys, tempfile, json, wave, struct, numpy as np

def main():
    source=pathlib.Path(__file__).resolve().parent
    with tempfile.TemporaryDirectory() as tmp:
        root=pathlib.Path(tmp); lib=root/'instrument.clap'; plan=root/'plan.json'; out=root/'out.wav'
        subprocess.run(['cc','-shared','-fPIC','-O2',str(source/'test_instrument376.c'),'-o',str(lib)],check=True)
        plan.write_text(json.dumps({'frames':600,'notes':[[30,300,0,60,127],[200,501,0,67,127]]}))
        cmd=[sys.executable,'-I',str(source/'plugin.py'),'--instrument',str(lib),str(plan),str(out),'test.avs.instrument']
        subprocess.run(cmd,check=True,capture_output=True,timeout=15)
        with wave.open(str(out),'rb') as w:
            assert w.getnframes()==600 and w.getnchannels()==2 and w.getframerate()==48000
            a=np.frombuffer(w.readframes(600),dtype='<i2').reshape(-1,2)/32768
        for start,end,amp in ((0,30,0),(30,200,.2),(200,300,.4),(300,501,.2),(501,600,0)):
            assert np.allclose(a[start:end],amp,atol=1e-4),(start,end,a[start:end])
        out.unlink();plan.write_text(json.dumps({'frames':600,'notes':[[30,300,0,60,127],[200,501,0,60,127]]}))
        assert subprocess.run(cmd,capture_output=True,timeout=15).returncode!=0 and not out.exists()
        # Exercise the same binary protocol used by the common C# realtime preview host.
        events=[([(0,60,127,0)],.2),([],.2),([(0,67,127,0)],.4),([(0,60,0,0)],.2),([(0,67,0,0)],0)]
        request=b''.join(struct.pack('<I',len(notes))+b''.join(bytes(n) for n in notes) for notes,_ in events)
        live=subprocess.run([sys.executable,'-I',str(source/'plugin.py'),'--live-instrument',str(lib),'test.avs.instrument'],input=request,capture_output=True,timeout=15,check=True)
        assert live.stdout[:8]==b'AVS377OK' and len(live.stdout)==8+len(events)*2048
        blocks=np.frombuffer(live.stdout[8:],dtype='<f4').reshape(len(events),256,2)
        for block,(_,amp) in zip(blocks,events):assert np.allclose(block,amp,atol=1e-5)
        # 403: actual worker receives old held notes, then one atomic reset/re-attack packet.
        # The C# scheduling/queue logic has a separate in-app self-test.
        seq=[[(0,60,127,0),(1,67,127,0)],[(0,60,0,0),(1,67,0,0),(1,67,127,0),(2,72,127,17)],[(1,67,0,0),(2,72,0,0)]]
        request=b''.join(struct.pack('<I',len(notes))+b''.join(bytes(n) for n in notes) for notes in seq)
        live=subprocess.run([sys.executable,'-I',str(source/'plugin.py'),'--live-instrument',str(lib),'test.avs.instrument'],input=request,capture_output=True,timeout=15,check=True)
        blocks=np.frombuffer(live.stdout[8:],dtype='<f4').reshape(3,256,2)
        assert np.allclose(blocks[0],.4,atol=1e-5) and np.allclose(blocks[1,:17],.2,atol=1e-5) and np.allclose(blocks[1,17:],.4,atol=1e-5) and np.allclose(blocks[2],0,atol=1e-5)
        print('PASS: real CLAP IPC ordered reset and re-attack packet')
        bad=subprocess.run([sys.executable,'-I',str(source/'plugin.py'),'--live-instrument',str(lib),'test.avs.instrument'],input=struct.pack('<I',129),capture_output=True,timeout=15)
        assert bad.returncode!=0 and bad.stdout==b'AVS377OK'
        print('PASS: live CLAP IPC / continuous state / polyphony / release / reject oversized packet')
    print('PASS: native CLAP instrument / sample offsets / polyphony / note off / reject overlap')
if __name__=='__main__':main()
