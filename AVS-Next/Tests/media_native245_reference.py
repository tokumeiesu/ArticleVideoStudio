"""Compile actual shared C color conversion; verify source wiring and descriptor oracle.
Does not compile Objective-C/AVFoundation, Flutter or Rust."""
import pathlib, tempfile, subprocess, struct, bisect, shutil
ROOT=pathlib.Path(__file__).resolve().parents[1]
H=ROOT/'Adapters/Apple/avs_native/ios/Classes'
with tempfile.TemporaryDirectory() as td:
 d=pathlib.Path(td);src=d/'test.c';exe=d/'test'
 src.write_text(r'''#include <assert.h>
#include <string.h>
#include "AvsDirectRgba245.h"
int main(void){
 const uint8_t b[24]={3,2,1,9, 6,5,4,8, 77,77,77,77, 9,8,7,0, 12,11,10,1, 99,99,99,99};
 uint8_t out[16]={0}; const uint8_t expected[]={1,2,3,255,4,5,6,255,7,8,9,255,10,11,12,255};
 assert(avs_direct_rgba245(b,12,out,16,2,2));assert(!memcmp(out,expected,16));
 assert(!avs_direct_rgba245(b,7,out,16,2,2));assert(!avs_direct_rgba245(b,12,out,15,2,2));assert(!avs_direct_rgba245(b,12,out,16,0,2));assert(!avs_direct_rgba245(b,12,out,16,SIZE_MAX,2));
 return 0;}
''')
 cc=shutil.which('cc') or shutil.which('clang')
 if cc:
  subprocess.run([cc,'-std=c99','-Wall','-Wextra','-Werror','-I',str(H),str(src),'-o',str(exe)],check=True);subprocess.run([str(exe)],check=True);print('[PASS] actual native RGBA helper: padded rows, channel order, opaque alpha, malformed capacities and overflow')
 else: print('[SKIP] C compiler unavailable')
 pts=[0,40000,123456,200000,200000,321000];duration=360000;path=b'/original.mp4'
 spool=struct.pack('<8s6IQ',b'AVSI245\0',32,24,25,1,len(pts),1,duration)+struct.pack('<6Q',*pts)
 assert len(spool)==40+len(pts)*8
 pcm=bytes((duration*48000+999999)//1000000*4)
 avd=struct.pack('<8s6I3Q2I',b'AVSD244\0',32,24,25,1,len(pts),1,duration,123,456,len(path),1)+path+spool[40:]+pcm
 assert struct.unpack_from('<I',avd,60)[0]==1 and len(avd)==64+len(path)+len(pts)*8+len(pcm)
 assert [bisect.bisect_right(pts,t)-1 for t in [0,39999,40000,123455,123456,200000,321000]]==[0,0,1,1,2,4,5]
 print('[PASS] independent native-index/AVD backend, duplicate PTS and PCM-offset oracle')
 rust=(ROOT/'Core/avs_core/src/direct_video.rs').read_text();native=(H/'AvsDirectVideo245.m').read_text();wave=(ROOT/'Core/avs_core/src/wave.rs').read_text();dart=(ROOT/'Flutter/lib/media_import.dart').read_text()
 for symbol in ('avs_next_apple_direct_open','avs_next_apple_direct_read','avs_next_apple_direct_close','avs_next_apple_direct_index'):
  assert symbol in native
  for os in ('ios','macos'):assert symbol in (ROOT/f'Adapters/Apple/avs_native/{os}/avs_native.podspec').read_text()
  assert symbol in rust or symbol in dart
 assert 'Some(&actual)!=pts.get(n)' in rust and 'state.last=Some((index,frame.clone()))' in rust and 'mux_direct_video' in dart and 'AVSI245' in wave
 assert 'AvsDirectVideo245.m' in (ROOT/'Tools/adapter_support.py').read_text()
 print('[PASS] native decoder, Rust ABI, import and Apple build staging source wiring (static)')
