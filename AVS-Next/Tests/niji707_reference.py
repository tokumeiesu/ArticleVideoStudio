"""Rotation transport: compile real Swift pixel transform and Kotlin tickets.
No platform SDK/device or Flutter execution is implied."""
import pathlib, shutil, subprocess, tempfile, unittest
ROOT=pathlib.Path(__file__).resolve().parents[1]
ANDROID=ROOT/'Adapters/Android'
IOS=ROOT/'Adapters/iOS/Niji705/ios/Classes'
class Test707(unittest.TestCase):
    @unittest.skipUnless(shutil.which('kotlinc') and shutil.which('java'),'JVM compiler required')
    def test_android_rotation_ticket(self):
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td);(p/'Main.kt').write_text('''
fun main(){var cases=0
for(sensor in listOf(0,90,180,270))for(front in listOf(false,true)){
 var ticket=AvsNijiRotation707(AvsNijiRotation707.angle(sensor,0,front));val original=ticket
 val reference=if(front)listOf(sensor,(sensor+90)%360,(sensor+180)%360,(sensor+270)%360) else listOf(sensor,(sensor+270)%360,(sensor+180)%360,(sensor+90)%360)
 for((i,screen) in listOf(0,90,180,270,0).withIndex()){
  val old=ticket;val angle=AvsNijiRotation707.angle(sensor,screen,front);check(angle==reference[i%4]);ticket=ticket.next(angle)
  check(ticket.revision==i);check((old===ticket)==(i==0));check(ticket.next(angle)===ticket);cases++
 }
 check(ticket.angle==original.angle && ticket!==original && ticket.revision==4)
 // A queued old frame cannot become valid again after a full rotation.
 check(original!==ticket)
};println("$cases Android rotation ticket transitions")}
''')
            subprocess.run(['kotlinc',str(ANDROID/'AvsNijiRotation707.kt'),str(p/'Main.kt'),'-include-runtime','-d',str(p/'test.jar')],check=True)
            subprocess.run(['java','-jar',str(p/'test.jar')],check=True)
    @unittest.skipUnless(shutil.which('swiftc'),'Swift compiler required')
    def test_ios_actual_copy(self):
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td);(p/'main.swift').write_text('''
var cases=0,pixels=0
for w in [1,2,3,7,19,64,127,640] {for h in [1,2,4,9,31,48,111,480] {for angle in [0,90,180,270] {for flip in [false,true] {
 let (dw,dh)=AvsNijiRotation707.size(w,h,angle),sp=w+5,dp=dw+3
 var src=[UInt32](repeating:0xAABBCCDD,count:sp*h),dst=[UInt32](repeating:0x11223344,count:dp*dh),expected=dst
 for y in 0..<h {for x in 0..<w {src[y*sp+x]=UInt32(y*w+x+1)}}
 // Independent source-to-destination forward mapping, not the copy's inverse mapping.
 for y in 0..<h {for x in 0..<w {
  var dx:Int,dy:Int
  switch angle {case 90:dx=h-1-y;dy=x;case 180:dx=w-1-x;dy=h-1-y;case 270:dx=y;dy=w-1-x;default:dx=x;dy=y}
  if flip {dx=dw-1-dx};expected[dy*dp+dx]=src[y*sp+x]
 }}
 let ok=src.withUnsafeBufferPointer{s in dst.withUnsafeMutableBufferPointer{d in AvsNijiRotation707.copy(s.baseAddress!,d.baseAddress!,width:w,height:h,sourceStride:sp,destinationStride:dp,angle:angle,flip:flip)}}
 precondition(ok && dst==expected);cases+=1;pixels+=w*h
}}}}
var a:[UInt32]=[1],b:[UInt32]=[0]
for angle in [-90,1,360] {let ok=a.withUnsafeBufferPointer{s in b.withUnsafeMutableBufferPointer{d in AvsNijiRotation707.copy(s.baseAddress!,d.baseAddress!,width:1,height:1,sourceStride:1,destinationStride:1,angle:angle,flip:false)}};precondition(!ok && b==[0])}
print("\\(cases) Swift rotation/flip/stride cases; \\(pixels) pixels verified")
''')
            subprocess.run(['swiftc','-O',str(IOS/'AvsNijiRotation707.swift'),str(p/'main.swift'),'-o',str(p/'test')],check=True)
            subprocess.run([str(p/'test')],check=True)
    def test_transport_and_build(self):
        for path,tokens in [(ANDROID/'AvsNijiTracker703.kt',['updateOrientation707(screenDegrees707())','value.orientation===ticket','latest.set(null)','val ticket=orientation707.get()','postRotate(ticket.angle.toFloat())','"orientation707" to orientation.revision']), (ANDROID/'build_adapter.py',["'AvsNijiRotation707.kt'"]), (IOS/'AvsNijiTracker705.swift',['screenAngle707()','scene.interfaceOrientation','self.revision707+=1;self.latest=nil','packet["orientation707"]=self.revision707','let buffer=try oriented707(source)','MPImage(pixelBuffer:buffer)','CVPixelBufferGetWidth(buffer)','AvsNijiRotation707.copy','connection.isVideoMirrored=false']), (ROOT/'Flutter/lib/niji_embedded696.dart',["packet['orientation707']",'_mobileOrientation707=null','orientation<_mobileOrientation707!','_neutral698={};clear();_clearPreview699();_notify();'])]:
            source=path.read_text()
            for token in tokens:self.assertIn(token,source)
if __name__=='__main__':unittest.main(verbosity=2)
