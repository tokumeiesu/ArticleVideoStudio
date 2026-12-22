"""Real FFmpeg HDR filter/PTS oracle. SDK-free, not an AVS runtime test."""
import pathlib, subprocess, tempfile, re, struct
ROOT=pathlib.Path(__file__).resolve().parents[1]
rust=(ROOT/'Core/avs_core/src/direct_video.rs').read_text()
filter_text=re.search(r'let filter=format!\("(zscale=[^"]+)"\)',rust).group(1).replace('{w}','96').replace('{h}','64')
assert '0|3=>DesktopSession::open_at_mode' in rust and 'backend==0{crate::video_hardware::decode_modes()}' in rust

def run(args):
 return subprocess.run(['ffmpeg','-hide_banner',*map(str,args)],capture_output=True,check=True,timeout=45)
def pts(stderr):
 return [int(x) for x in re.findall(rb'Parsed_showinfo_.*? n:\s*\d+\s+pts:\s*(\d+)\s+pts_time:',stderr)]
with tempfile.TemporaryDirectory() as td:
 d=pathlib.Path(td)
 for transfer in ['smpte2084','arib-std-b67']:
  src=d/(transfer+'.mkv')
  run(['-v','error','-f','lavfi','-i','testsrc2=s=96x64:r=25:d=6','-vf',f"select='not(eq(mod(n,7),2))',format=yuv420p10le,setparams=range=limited:color_primaries=bt2020:color_trc={transfer}:colorspace=bt2020nc",'-fps_mode','vfr','-c:v','libx265','-threads:v','1','-g','25','-x265-params',f'pools=1:frame-threads=1:log-level=error:colorprim=bt2020:transfer={transfer}:colormatrix=bt2020nc',src])
  common=['-nostdin','-v','info','-xerror','-protocol_whitelist','file','-threads','2']
  suffix=['-i',src,'-map','0:V:0','-an','-sn','-dn','-filter_threads','1']
  out=['-fps_mode','passthrough','-threads:v','1','-pix_fmt','rgba','-f','rawvideo','pipe:1']
  baseline=run(common+suffix+['-vf','settb=AVTB,showinfo']+out)
  mapped=run(common+suffix+['-vf',filter_text]+out)
  assert pts(baseline.stderr)==pts(mapped.stderr) and len(pts(mapped.stderr))>100
  assert len(mapped.stdout)==len(pts(mapped.stderr))*96*64*4 and mapped.stdout!=baseline.stdout
  sought=run(common+['-ss','3.000000','-copyts','-start_at_zero']+suffix+['-vf',filter_text]+out)
  at=pts(mapped.stderr).index(pts(sought.stderr)[0]);assert pts(sought.stderr)==pts(mapped.stderr)[at:]
  assert sought.stdout==mapped.stdout[at*96*64*4:]
  assert all(x==255 for x in mapped.stdout[3::4])
  print('[PASS] FFmpeg 10-bit',transfer,'HDR→SDR, original VFR PTS and seek RGBA parity')
  assert struct.unpack_from('<I',bytes(60)+struct.pack('<I',3),60)[0]==3
w=(ROOT/'Core/avs_core/src/wave.rs').read_text();o=(ROOT/'Core/avs_core/src/opus_audio.rs').read_text()
assert 'p.verify()?;' in w and 'source.verify_original()' in w and 'PcmLocation::Opus(source)=>source.verify()' in w
assert 'let mut f=std::io::BufWriter::new(file);' in w and 'if result.is_err(){let _=std::fs::remove_file(dest);}' in w
assert 'pub(crate) fn verify(&self)' in o
print('[PASS] static PCM source-stamp and streaming analysis wiring; Rust execution not tested')
