"""Run production-declared local FLV probe argv, no real key or network.
Independent host test, not Dart/Flutter execution."""
import ast,json,re,pathlib,shutil,subprocess,tempfile
root=pathlib.Path(__file__).resolve().parents[1]
s=(root/'Flutter/lib/platform/encoder_probe.dart').read_text()
m=re.search(r'const localFlvProbeArgs=<String>(\[.*?\]);',s)
args=ast.literal_eval(m.group(1));assert args[-1]=='pipe:1' and not any('://' in a for a in args)
ffmpeg=shutil.which('ffmpeg');ffprobe=shutil.which('ffprobe')
if not ffmpeg or not ffprobe:raise SystemExit('FFmpeg/ffprobe required for independent host probe')
def run(exe,args):return subprocess.run([exe,*args],capture_output=True,check=True,timeout=15).stdout
protocols=run(ffmpeg,['-hide_banner','-protocols']).decode();assert 'rtmps' in protocols.split('Output:',1)[1].split()
tls=subprocess.run([ffmpeg,'-hide_banner','-h','protocol=tls'],capture_output=True,check=True,timeout=15);assert b'-tls_verify' in tls.stdout+tls.stderr
out=run(ffmpeg,args);assert out.startswith(b'FLV') and len(out)>13
with tempfile.TemporaryDirectory() as tmp:
 f=pathlib.Path(tmp)/'test.flv';f.write_bytes(out)
 data=json.loads(run(ffprobe,['-v','error','-show_streams','-of','json',str(f)]))
 streams={v['codec_type']:v for v in data['streams']}
 assert streams['video']['codec_name']=='h264' and streams['video']['width']==64 and streams['video']['height']==64
 assert streams['audio']['codec_name']=='aac' and streams['audio']['sample_rate']=='48000' and streams['audio']['channels']==2
print(f'[PASS] actual local H.264 + AAC FLV encode ({len(out)} bytes), ffprobe verification, RTMPS output and TLS option listed; no network')
