"""Host JVM JNI ABI + actual Kotlin helper test; not an Android SDK test."""
import pathlib, tempfile, subprocess, shutil, struct, sys
ROOT=pathlib.Path(__file__).resolve().parents[1];A=ROOT/'Adapters/Android'
with tempfile.TemporaryDirectory() as td:
 d=pathlib.Path(td);javac=shutil.which('javac');java=shutil.which('java');cxx=shutil.which('c++')
 if javac and java and cxx and sys.platform.startswith('linux'):
  jdk=pathlib.Path(javac).resolve().parent.parent
  (d/'AvsDirectVideo246.java').write_text('''import java.nio.*; import java.nio.charset.StandardCharsets;
public class AvsDirectVideo246 {
 int n=0; boolean closed=false; static int closes=0;
 public static AvsDirectVideo246 open(byte[] path,int w,int h){if(!new String(path,StandardCharsets.UTF_8).equals("動画😀.mp4")||w!=2||h!=1)throw new IllegalArgumentException();return new AvsDirectVideo246();}
 public static AvsDirectVideo246 openAt(byte[] path,int w,int h,long seek){if(seek!=3000000)throw new IllegalArgumentException();return open(path,w,h);}
 public long read(ByteBuffer dst){if(closed)throw new IllegalStateException();if(n==2)return -1;if(dst!=null){if(dst.capacity()!=8)throw new IllegalArgumentException();for(int i=0;i<8;i++)dst.put(i,(byte)(n*16+i));}return n++*123456L;}
 public void close(){closed=true;closes++;}
 static native void exercise(); public static void main(String[] args){System.load(args[0]);exercise();if(closes!=2)throw new AssertionError(closes);System.out.println("[PASS] actual JNI bridge: UTF-8, worker attach/detach, direct buffer, PTS, EOS, exception recovery, close");}
}''',encoding='utf8')
  (d/'driver.cpp').write_text(r'''#include <jni.h>
#include <thread>
#include <cassert>
#include <cstdint>
#include <cstddef>
extern "C" void* avs_next_android_direct_open(const char*,uint32_t,uint32_t);
extern "C" void* avs_next_android_direct_open_at(const char*,uint32_t,uint32_t,uint64_t);
extern "C" int avs_next_android_direct_read(void*,uint8_t*,size_t,uint64_t*);
extern "C" void avs_next_android_direct_close(void*);
extern "C" JNIEXPORT void JNICALL Java_AvsDirectVideo246_exercise(JNIEnv*,jclass){
 std::thread t([]{assert(!avs_next_android_direct_open("bad",2,1));auto h=avs_next_android_direct_open(u8"動画😀.mp4",2,1);assert(h);uint64_t pts=999;uint8_t buf[8]={};
 assert(avs_next_android_direct_read(h,buf,7,&pts)==-1);assert(avs_next_android_direct_read(h,nullptr,0,&pts)==1&&pts==0);assert(avs_next_android_direct_read(h,buf,8,&pts)==1&&pts==123456);for(int i=0;i<8;i++)assert(buf[i]==16+i);assert(avs_next_android_direct_read(h,buf,8,&pts)==0);avs_next_android_direct_close(h);assert(!avs_next_android_direct_open_at(u8"動画😀.mp4",2,1,4000000));h=avs_next_android_direct_open_at(u8"動画😀.mp4",2,1,3000000);assert(h);avs_next_android_direct_close(h);});t.join();}
''',encoding='utf8')
  subprocess.run([javac,'-encoding','UTF-8',str(d/'AvsDirectVideo246.java')],check=True)
  lib=d/'libtest.so';subprocess.run([cxx,'-std=c++17','-shared','-fPIC','-pthread','-I'+str(jdk/'include'),'-I'+str(jdk/'include/linux'),'-DAVS_JNI_CLASS="AvsDirectVideo246"',str(A/'AvsDirectBridge246.cpp'),str(d/'driver.cpp'),'-o',str(lib)],check=True)
  subprocess.run([java,'-cp',str(d),'AvsDirectVideo246',str(lib)],check=True)
 else: print('[SKIP] host Linux JDK/C++ unavailable')
 kotlin=shutil.which('kotlinc')
 if kotlin and java:
  k=(A/'AvsDirectVideo246.kt').read_text();v=(A/'AvsMediaVideo.kt').read_text();color=v[v.index('    internal fun sdrPixel'):v.index('    private fun convert')]
  rgba=next(l.strip() for l in k.splitlines() if l.strip().startswith('internal fun rgbaWord'));header=next(l.strip() for l in k.splitlines() if l.strip().startswith('internal fun header'))
  (d/'test.kt').write_text('import java.nio.*\n'+color+'\n'+rgba+'\n'+header+'''\nfun main(){check(rgbaWord(0xff010203.toInt())==0x010203ff);check(rgbaWord(sdrPixel(16,0,0,false,true))==255);check(rgbaWord(sdrPixel(235,0,0,false,true))==-1);val b=header(2,1,24000,1001,3,true,200000);print(b.joinToString(""){"%02x".format(it.toInt() and 255)})}''')
  jar=d/'test.jar';subprocess.run([kotlin,str(d/'test.kt'),'-include-runtime','-d',str(jar)],check=True);out=subprocess.check_output([java,'-jar',str(jar)],text=True)
  assert bytes.fromhex(out)==struct.pack('<8s6IQ',b'AVSI246\0',2,1,24000,1001,3,1,200000)
  print('[PASS] actual Kotlin RGBA word and Android index header, legacy SDR helper')
 else: print('[SKIP] Kotlin/JVM unavailable')
 rust=(ROOT/'Core/avs_core/src/direct_video.rs').read_text();wave=(ROOT/'Core/avs_core/src/wave.rs').read_text();dart=(ROOT/'Flutter/lib/media_import.dart').read_text();build=(A/'build_adapter.py').read_text()
 assert '2=>AndroidSession::open' in rust and 'Some(&actual)!=pts.get(n)' in rust and 'AVSI246' in wave and 'directIndex' in dart and 'libavs_android_video.so' in build
 assert 'AvsDirectVideo246.index' in build and 'System.loadLibrary("avs_android_video")' in build
 print('[PASS] static Android direct backend import/playback/build wiring')
