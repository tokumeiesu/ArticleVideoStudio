import 'package:flutter_test/flutter_test.dart';
import '../lib/timeline_gesture.dart';
import '../lib/daw_instruments.dart';
void main(){
 test('MIDI tail extension and reversible left trim use project ticks',(){
  final right=TimelineGesture(id:'m',ids:['m'],revision:1,start:1000,duration:2000,ticksPerPixel:10,trim:true,allowExtend:true,maxTrimDuration:5000);
  right.pixels=100;expect(right.trimmedDuration,3000);expect(right.trimmedStart,1000);
  final left=TimelineGesture(id:'m',ids:['m'],revision:1,start:1000,duration:2000,ticksPerPixel:10,trim:true,leftTrim:true,allowExtend:true,maxTrimDuration:2200);
  left.pixels=-100;expect(left.trimmedDuration,2200);expect(left.trimmedStart,800);
 });
 test('drum names cover assigned notes outside common percussion set',(){expect(drumLabel584(36),'Kick');expect(drumLabel584(127),'MIDI 127');expect(drumNote(60),'C4');});
}
