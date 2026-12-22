"""Real CLAP parameter events, using a tiny native stereo gain fixture."""
import json, pathlib, subprocess, sys, tempfile, wave
import numpy as np

def main():
    src=pathlib.Path(__file__).resolve().parent
    with tempfile.TemporaryDirectory() as tmp:
        d=pathlib.Path(tmp);lib=d/'gain.clap';inp=d/'in.wav';out=d/'out.wav';plan=d/'points.json'
        subprocess.run(['cc','-shared','-fPIC','-O2',str(src/'test_automation380.c'),'-o',str(lib)],check=True)
        command=[sys.executable,'-I',str(src/'plugin.py')]
        rows=json.loads(subprocess.check_output(command+['--params',str(lib),'test.avs.automation']))
        assert len(rows)==1 and rows[0]['id']==42 and rows[0]['maximum']==1
        with wave.open(str(inp),'wb') as w:
            w.setnchannels(2);w.setsampwidth(2);w.setframerate(48000);w.writeframes(np.full(1024,16000,dtype='<i2').tobytes())
        plan.write_text(json.dumps([[13,42,.25],[300,42,.5],[400,42,0]]))
        cmd=command+['--automate',str(lib),str(inp),str(out),'test.avs.automation',str(plan)]
        subprocess.run(cmd,check=True)
        with wave.open(str(out),'rb') as w: y=np.frombuffer(w.readframes(512),dtype='<i2').reshape(-1,2)
        assert np.all(y[:13]==16000) and np.all(y[13:300]==4000) and np.all(y[300:400]==8000) and np.all(y[400:]==0)
        out.unlink();plan.write_text(json.dumps([[13,42,1.5]]))
        assert subprocess.run(cmd,capture_output=True).returncode!=0 and not out.exists()
        print('PASS: CLAP parameter metadata, sample-accurate automation, invalid value rejected')
if __name__=='__main__':main()
