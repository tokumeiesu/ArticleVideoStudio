"""Independent FFmpeg host probe: production argv, stream types and hybrid recovery.
Does not run Dart, AVS, GPU, capture or a network stream."""
import ast,json,pathlib,re,shutil,struct,subprocess,tempfile,time,unittest
ROOT=pathlib.Path(__file__).resolve().parents[1]
SRC=(ROOT/'Flutter/lib/platform/encoder_probe.dart').read_text()
FF=shutil.which('ffmpeg');FP=shutil.which('ffprobe')
def args(name):return ast.literal_eval(re.search(r'const '+name+r'=<String>(\[.*?\]);',SRC).group(1))
def command(codec,hybrid,path):return [FF,*args('liveProbeInputArgs'),'-c:v',codec,*args('liveProbeCommonArgs'),*args('liveProbeHybridArgs' if hybrid else 'liveProbeFlvArgs'),str(path)]
def streams(path):
    p=subprocess.run([FP,'-v','error','-show_streams','-of','json',str(path)],capture_output=True,check=True,timeout=15)
    return {s['codec_type']:s for s in json.loads(p.stdout)['streams']}
def boxes(path):
    data=path.read_bytes();out=[];i=0
    while i+8<=len(data):
        size,kind=struct.unpack_from('>I4s',data,i);header=8
        if size==1:
            if i+16>len(data):break
            size=struct.unpack_from('>Q',data,i+8)[0];header=16
        if size==0:size=len(data)-i
        if size<header or i+size>len(data):break
        out.append(kind);i+=size
    return out
@unittest.skipUnless(FF and FP,'FFmpeg / ffprobe unavailable')
class LiveFormats(unittest.TestCase):
    def test_local_formats(self):
        with tempfile.TemporaryDirectory() as td:
            for codec,hybrid,expected in [('libx265',False,'hevc'),('libx265',True,'hevc'),('libaom-av1',True,'av1')]:
                with self.subTest(codec=codec,hybrid=hybrid):
                    p=pathlib.Path(td)/f'{codec}-{hybrid}.{"mp4" if hybrid else "flv"}'
                    subprocess.run(command(codec,hybrid,p),capture_output=True,check=True,timeout=15)
                    s=streams(p);self.assertEqual(s['video']['codec_name'],expected);self.assertEqual(s['audio']['codec_name'],'aac');self.assertEqual(s['audio']['channels'],2)
                    self.assertEqual(s['audio']['sample_rate'],'48000')
                    if hybrid:
                        b=boxes(p);self.assertIn(b'moov',b);self.assertNotIn(b'moof',b)
                    subprocess.run([FF,'-v','error','-xerror','-i',str(p),'-map','0:v:0','-map','0:a:0','-f','null','-'],capture_output=True,check=True,timeout=15)
    def test_interrupted_hevc_hybrid(self):
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td)/'interrupt.mp4';cmd=command('libx265',True,p)
            # Pace an indefinite-ish local source and flush completed fragments.
            cmd[cmd.index('-t')+1]='15';cmd[cmd.index('-f'):cmd.index('-f')]=['-re']
            cmd[cmd.index('-c:v')+2:cmd.index('-c:v')+2]=['-preset','ultrafast','-tune','zerolatency']
            cmd[-1:-1]=['-flush_packets','1']
            proc=subprocess.Popen(cmd,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
            try:
                until=time.monotonic()+8
                while time.monotonic()<until and proc.poll() is None:
                    if p.exists() and b'moof' in boxes(p) and b'mdat' in boxes(p):break
                    time.sleep(.1)
                self.assertIsNone(proc.poll());self.assertIn(b'moof',boxes(p))
            finally:
                proc.kill();proc.wait(timeout=5)
            s=streams(p);self.assertEqual(s['video']['codec_name'],'hevc');self.assertEqual(s['audio']['codec_name'],'aac')
            dest=pathlib.Path(td)/'recovered.mp4'
            subprocess.run([FF,'-v','error','-i',str(p),'-map','0','-c','copy',str(dest)],capture_output=True,check=True,timeout=15)
            self.assertIn(b'moov',boxes(dest));self.assertEqual(streams(dest)['video']['codec_name'],'hevc')
    def test_wiring(self):
        dock=(ROOT/'Flutter/lib/media_source_dock.dart').read_text();panel=(ROOT/'Flutter/lib/live_format_probe.dart').read_text()
        self.assertIn('if(youtubeSetup!=null&&!streaming)const LiveFormatProbePanel()',dock)
        self.assertIn('await probeLiveFormats()',panel);self.assertIn('!liveFormatProbeSupported?null:run',panel)
        self.assertIn('liveFormatProbeSupported=>platform.mediaFfmpegCandidates().isNotEmpty',SRC);self.assertIn('hybrid_fragmented',SRC);self.assertNotIn('://',' '.join(args('liveProbeInputArgs')+args('liveProbeHybridArgs')+args('liveProbeFlvArgs')))
if __name__=='__main__':unittest.main(verbosity=2)
