"""Linux test: build a tiny native CLAP fixture outside the source tree and verify stateful blocks."""
import pathlib, subprocess, sys, tempfile, numpy as np

def main():
    source=pathlib.Path(__file__).resolve().parent
    with tempfile.TemporaryDirectory() as tmp:
        lib=pathlib.Path(tmp)/'test.clap'
        subprocess.run(['cc','-shared','-fPIC','-O2',str(source/'test_live_clap.c'),'-o',str(lib)],check=True)
        with subprocess.Popen([sys.executable,'-I',str(source/'plugin.py'),'--live',str(lib),'test.avs.gain'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE) as p:
            try:
                assert p.stdout.read(8)==b'AVS369OK'
                x=np.full(512,.8,dtype='<f4')
                for gain in (.5,.25,.25):
                    p.stdin.write(x.tobytes());p.stdin.flush()
                    y=np.frombuffer(p.stdout.read(2048),dtype='<f4');assert np.allclose(y,x*gain)
                p.stdin.close();assert p.wait(timeout=5)==0
            finally:
                if p.poll() is None:p.kill()
        print('PASS: native CLAP, persistent block state, clean exit')
if __name__=='__main__':main()
