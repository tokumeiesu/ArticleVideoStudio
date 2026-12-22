"""Independent timing/RIFF/codec reference. Native CLAP fixture, optional FFmpeg codec cross-check.
Does not execute Rust/Flutter implementation."""
import math, pathlib, struct, subprocess, sys, tempfile, shutil
from daw_live_effect_reference import packet, WORKER, ROOT

def check():
    count=0
    for rate in [1000,44100,48000,90000,1000000]:
        for fps in [24,30,60]:
            for start in [0,1,123,987654]:
                for duration in [1,rate//fps,rate//fps+1,rate*30]:
                    a=(start*48000+rate-1)//rate
                    b=((start+duration)*48000+rate-1)//rate
                    frames=b-a
                    slots=(duration*fps+rate-1)//rate*(48000//fps)
                    assert 0<=slots-frames<48000//fps+1
                    assert 0<=frames<=1440000
                    count+=1
    print(f'[PASS] FX AVI rational sample range and final frame padding ({count} independent cases)')

def native():
    with tempfile.TemporaryDirectory() as t:
        root=pathlib.Path(t);lib=root/'gain.clap'
        subprocess.run(['cc','-shared','-fPIC','-O2',str(ROOT/'Tests/legacy_daw_worker/test_automation380.c'),'-o',str(lib)],check=True)
        n=4801
        samples=[v for i in range(n) for v in (.6*math.sin(i*math.tau*440/48000),-.3*math.sin(i*math.tau*440/48000))]
        raw=struct.pack(f'<{len(samples)}f',*samples)
        blocks=[raw[i:i+2048] for i in range(0,len(raw),2048)]
        cmd=[sys.executable,'-I','-B',str(WORKER),'--live-params390',str(lib),'test.avs.automation']
        p=subprocess.run(cmd,input=bytes(4)+b''.join(packet(b,{42:.5} if i==0 else {}) for i,b in enumerate(blocks)),capture_output=True,timeout=30,check=True)
        assert p.stdout[:8]==b'AVS389OK' and len(p.stdout)==16+len(blocks)*2048
        wet=b''.join(p.stdout[16+i*2048:16+i*2048+len(b)] for i,b in enumerate(blocks))
        expected=struct.unpack(f'<{n*2}f',raw);actual=struct.unpack(f'<{n*2}f',wet)
        assert all(abs(a-b*.5)<1e-7 for a,b in zip(actual,expected))
        hdr=struct.pack('<4sI8sIHHIIHH4sII4sI',b'RIFF',48+len(wet),b'WAVEfmt ',16,3,2,48000,384000,8,32,b'fact',4,n,b'data',len(wet))
        assert len(hdr)==56
        wav=root/'fx.wav';wav.write_bytes(hdr+wet)
        print('[PASS] real CLAP processed 4801 stereo frames; exact Float32 staged WAV including final partial block (reference)')
        if shutil.which('ffmpeg') and shutil.which('ffprobe'):
            opus=root/'fx.opus';subprocess.run(['ffmpeg','-v','error','-i',str(wav),'-c:a','libopus','-b:a','128k',str(opus)],check=True)
            decoded=subprocess.check_output(['ffmpeg','-v','error','-i',str(opus),'-f','f32le','-'])
            assert len(decoded)==n*8
            # Reference only: AVI audio padded to 30 fps frame boundary, actual mux via ffmpeg.
            padded=((n+1599)//1600)*1600;avi=root/'fx.avi'
            subprocess.run(['ffmpeg','-v','error','-f','lavfi','-i','color=c=black:s=64x64:r=30','-i',str(wav),'-af',f'apad=whole_len={padded}','-frames:v',str(padded//1600),'-c:v','mjpeg','-threads:v','1','-c:a','pcm_s16le','-t',str(padded/48000),str(avi)],check=True)
            decoded=subprocess.check_output(['ffmpeg','-v','error','-i',str(avi),'-map','0:a:0','-f','s16le','-'])
            assert len(decoded)==padded*4, (len(decoded),padded*4)
            assert decoded[n*4:]==bytes((padded-n)*4)
            print(f'[PASS] independent FFmpeg codec reference: Opus {n} frames; AVI {padded} frames ({padded-n} silent padding)')
if __name__=='__main__':
    check()
    if '--native' in sys.argv:native()
