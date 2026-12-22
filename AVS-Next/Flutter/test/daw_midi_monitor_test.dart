import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/daw_midi_monitor.dart';
List<double> pcm(Uint8List b){final v=ByteData.sublistView(b);return List.generate(b.length~/4,(i)=>v.getFloat32(i*4,Endian.little));}
void main(){
  test('legacy fixed polyphony, independent release, silence',(){
    final a=DawMonitorVoices(),b=DawMonitorVoices();
    a.note(0,60,100);b.note(0,60,100);b.note(0,67,100);
    final one=pcm(a.render(256)),two=pcm(b.render(256));
    expect(two,isNot(one));expect(two.any((s)=>s.abs()>.001),isTrue);
    for(var i=0;i<two.length;i+=2){expect(two[i],two[i+1]);}
    b.note(0,60,0);b.render(1024);expect(b.active,1);
    b.note(0,67,0);b.render(1024);expect(b.active,0);expect(pcm(b.render(256)).every((s)=>s==0),isTrue);
  });
  test('voice bound and retrigger / zero velocity',(){
    final v=DawMonitorVoices();for(var i=0;i<64;i++){v.note(0,i,127);}
    expect(v.active,32);expect(pcm(v.render(256)).every((s)=>s.isFinite&&s.abs()<=.951),isTrue);
    v.clear();v.note(9,36,100);v.note(9,36,80);expect(v.active,1);v.note(9,36,0);v.render(1024);expect(v.active,0);
    expect(()=>v.note(16,60,80),throwsArgumentError);
  });
}
