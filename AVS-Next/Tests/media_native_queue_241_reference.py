"""Test actual portable portions of native handoff; SDK/device tests separate."""
from pathlib import Path
import subprocess, tempfile, shutil, threading, time, bisect
ROOT=Path(__file__).resolve().parents[1]

def extract(s, start, end):
    a=s.index(start);return s[a:s.index(end,a)]

with tempfile.TemporaryDirectory() as tmp:
    d=Path(tmp)
    compiler=shutil.which('kotlinc')
    if compiler:
        mp4=(ROOT/'Adapters/Android/AvsMp4Export.kt').read_text()
        video=(ROOT/'Adapters/Android/AvsMediaVideo.kt').read_text()
        raw=extract(mp4,'    private fun readRawRgba(', '    private fun frame(').replace('private fun','fun',1)
        color=extract(video,'    internal fun sdrPixel(', '    private fun convert(').replace('internal fun','fun',1)
        code='import java.io.File\nfun checkCancel(f:File){check(!f.exists())}\n'+raw+color+'''
fun main(args:Array<String>){
 val file=File(args[0]);val cancel=File(args[1]);val p=IntArray(4)
 file.writeBytes(byteArrayOf(1,2,3,4, -1,0,127,-1, 0,-1,0,-1, 0,0,-1,-128))
 readRawRgba(file,2,2,p,cancel)
 check(p.contentEquals(intArrayOf(0x04010203,0xffff007f.toInt(),0xff00ff00.toInt(),0x800000ff.toInt())))
 check(sdrPixel(16,0,0,false,true)==0xff000000.toInt())
 check(sdrPixel(235,0,0,false,true)==0xffffffff.toInt())
 check(sdrPixel(255,0,0,true,false)==0xffffffff.toInt())
 check(sdrPixel(81,-38,112,false,false)==0xffff0000.toInt() || (sdrPixel(81,-38,112,false,false) ushr 16 and 255)>=250)
 cancel.createNewFile();check(runCatching{readRawRgba(file,2,2,p,cancel)}.isFailure);cancel.delete()
 file.writeBytes(byteArrayOf(0));check(runCatching{readRawRgba(file,2,2,p,cancel)}.isFailure)
 println("[PASS] Kotlin actual raw RGBA reader, cancellation/short read and legacy YUV pixel conversion")
}
'''
        (d/'Test.kt').write_text(code);subprocess.run([compiler,str(d/'Test.kt'),'-include-runtime','-d',str(d/'test.jar')],check=True)
        subprocess.run(['java','-jar',str(d/'test.jar'),str(d/'frame'),str(d/'cancel')],check=True)
    else:print('[SKIP] Kotlin compiler unavailable')
    c=(ROOT/'Adapters/Apple/avs_native/ios/Classes/AvsMp4Export239.m').read_text()
    fn=extract(c,'static void avs_rgba_bgra241(', 'static int avs_read239(')
    (d/'test.c').write_text('#include <stdint.h>\n#include <assert.h>\n#include <stdio.h>\n'+fn+'int main(void){uint8_t p[]={255,30,60,255, 200,100,50,128, 255,255,255,0};avs_rgba_bgra241(p,12);uint8_t want[]={60,30,255,255,25,50,100,255,0,0,0,255};for(int i=0;i<12;i++)assert(p[i]==want[i]);puts("[PASS] C actual RGBA to opaque BGRA conversion");}\n')
    subprocess.run(['cc','-std=c11','-Wall','-Werror',str(d/'test.c'),'-o',str(d/'test')],check=True);subprocess.run([str(d/'test')],check=True)
    # Independent single-slot reference exercises atomic publication + slow consumer.
    got=[];errors=[];frame=d/'queue-frame';partial=d/'queue-partial'
    def consumer():
        try:
            for n in range(31):
                deadline=time.monotonic()+3
                while not frame.exists():
                    assert time.monotonic()<deadline;time.sleep(.001)
                got.append(frame.read_bytes());time.sleep(.002);frame.unlink()
        except BaseException as e:errors.append(e)
    t=threading.Thread(target=consumer);t.start()
    for i in range(31):
        deadline=time.monotonic()+3
        while frame.exists():
            assert time.monotonic()<deadline;time.sleep(.001)
        partial.write_bytes(bytes([i])*4096);partial.rename(frame)
    t.join(5);assert not t.is_alive() and not errors and got==[bytes([i])*4096 for i in range(31)]
    print('[PASS] independent single-slot backpressure and exact bytes (31 frames)')
    pts=[0,40000,120000,140000,300000];targets=[0,33333,66667,100000,133333,166667,200000,233333,266667,300000]
    assert [bisect.bisect_right(pts,t)-1 for t in targets]==[0,0,1,1,2,3,3,3,3,4]
    print('[PASS] independent nonuniform PTS to CFR hold reference')
