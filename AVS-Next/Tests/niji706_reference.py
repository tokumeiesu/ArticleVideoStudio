"""Actual Kotlin/Swift delegate lifecycle with test engines; no MediaPipe execution."""
import pathlib, shutil, subprocess, tempfile, unittest
ROOT=pathlib.Path(__file__).resolve().parents[1]
ANDROID=ROOT/'Adapters/Android'; IOS=ROOT/'Adapters/iOS/Niji705/ios/Classes'
class Test706(unittest.TestCase):
    @unittest.skipUnless(shutil.which('kotlinc') and shutil.which('java'),'JVM compiler required')
    def test_kotlin_delegate(self):
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td);(p/'Main.kt').write_text('''
fun main(){for(mask in 0..15){val log=mutableListOf<String>();var count=0
val owner=AvsNijiDelegate706<String>({gpu->log.add(if(gpu)"newGPU" else "newCPU");if((gpu&&mask and 1!=0)||(!gpu&&mask and 2!=0))throw IllegalStateException("create");count++;check(count==1);if(gpu)"GPU" else "CPU"},{log.add("close$it");count--;check(count==0)})
var failed=false;try{owner.start();val output=owner.infer{log.add("infer$it");if((it=="GPU"&&mask and 4!=0)||(it=="CPU"&&mask and 8!=0))throw IllegalStateException("infer");it};check(owner.backend==if(output=="GPU")"GPU" else "CPU fallback")}catch(_:IllegalStateException){failed=true}finally{owner.close();owner.close()}
val cpu=mask and 1!=0||mask and 4!=0;check(failed==(cpu&&(mask and 2!=0||mask and 8!=0)));check(log.count{it=="newGPU"}==1);check(log.count{it=="newCPU"}==(if(cpu)1 else 0));check(count==0);check(owner.backend=="")
if(mask and 1==0&&mask and 4!=0)check(log.indexOf("closeGPU")<log.indexOf("newCPU"))
};println("16 Kotlin lifecycle cases")}
''')
            subprocess.run(['kotlinc',str(ANDROID/'AvsNijiDelegate706.kt'),str(p/'Main.kt'),'-include-runtime','-d',str(p/'test.jar')],check=True)
            subprocess.run(['java','-jar',str(p/'test.jar')],check=True)
    @unittest.skipUnless(shutil.which('swiftc'),'Swift compiler required')
    def test_swift_delegate(self):
        with tempfile.TemporaryDirectory() as td:
            p=pathlib.Path(td);(p/'main.swift').write_text('''
enum Failure:Error{case test}
final class Engine{let name:String;let release:()->Void;init(_ name:String,_ release:@escaping()->Void){self.name=name;self.release=release};deinit{release()}}
for mask in 0...15 {var log=[String]();var count=0
let owner=AvsNijiDelegate706<Engine>{gpu in let name=gpu ? "GPU":"CPU";log.append("new"+name);if (gpu && mask&1 != 0) || (!gpu && mask&2 != 0){throw Failure.test};count+=1;precondition(count==1);return Engine(name){log.append("close"+name);count-=1;precondition(count==0)}}
var failed=false;do{try owner.start();let output=try owner.infer{engine in log.append("infer"+engine.name);if (engine.name=="GPU" && mask&4 != 0) || (engine.name=="CPU" && mask&8 != 0){throw Failure.test};return engine.name};precondition(owner.backend==(output=="GPU" ? "GPU":"CPU fallback"))}catch{failed=true};owner.close();owner.close()
let cpu=mask&1 != 0 || mask&4 != 0;precondition(failed==(cpu && (mask&2 != 0 || mask&8 != 0)));precondition(log.filter{$0=="newGPU"}.count==1);precondition(log.filter{$0=="newCPU"}.count==(cpu ? 1:0));precondition(count==0 && owner.backend=="")
if mask&1 == 0 && mask&4 != 0 {precondition(log.firstIndex(of:"closeGPU")! < log.firstIndex(of:"newCPU")!)}
};print("16 Swift lifecycle cases")
''')
            subprocess.run(['swiftc','-O',str(IOS/'AvsNijiDelegate706.swift'),str(p/'main.swift'),'-o',str(p/'test')],check=True)
            subprocess.run([str(p/'test')],check=True)
    def test_integration(self):
        for p,tokens in [(ANDROID/'AvsNijiTracker703.kt',['Delegate.GPU else Delegate.CPU','runner.start()','runner.infer{it.detectForVideo','runner.backend','landmarker?.close()']), (IOS/'AvsNijiTracker705.swift',['gpu ? .gpu : .cpu','try runner.start()','engine.infer{try $0.detect','backend:engine.backend','landmarker?.close()']), (ANDROID/'build_adapter.py',["'AvsNijiDelegate706.kt'"]), (ROOT/'Flutter/lib/niji_embedded696.dart',["packet['backend706']","'GPU','CPU','CPU fallback'","void _finish(){backend706=null"]), (ROOT/'Flutter/lib/niji_live607.dart',['Inference delegate: ${tracker.backend706}'])]:
            s=p.read_text()
            for token in tokens:self.assertIn(token,s)
if __name__=='__main__':unittest.main(verbosity=2)
