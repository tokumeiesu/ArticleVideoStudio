import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/daw_native_midi.dart';

String hex(List<int> bytes)=>bytes.map((x)=>x.toRadixString(16).padLeft(2,'0')).join();
void main(){
 test('mobile SMF matches legacy desktop worker retrigger fixture',(){
   final t=DawMidiTake(120);
   t.feed([0x90,60,0xf8,100],0);t.feed([64,80],250000);
   t.feed([0x80,60,0,0x90,64,90,64,0],500000);
   expect(hex(t.finish(750000)),'4d546864000000060000000101e04d54726b0000002600ff510307a12000903c6481709040508170803c00008040000090405a01804000816fff2f00');
 });
 test('monitor emits parsed notes without altering SMF',(){
   final notes=<List<int>>[];
   final a=DawMidiTake(120,onNote:(ch,key,vel)=>notes.add([ch,key,vel]));
   final b=DawMidiTake(120);
   for(final t in [a,b]){t.feed([0x90,60,100,64,90],0);t.feed([0x80,60,0],250000);}
   expect(notes,[[0,60,100],[0,64,90],[0,60,0]]);
   expect(a.finish(500000),b.finish(500000));
 });
 test('held note, monotonic time, empty take',(){
   final t=DawMidiTake(60);t.feed([0x99,36,100],0);
   expect(t.finish(1000000).length,greaterThan(22));
   expect(()=>DawMidiTake(120).finish(0),throwsStateError);
   final invalid=DawMidiTake(120);invalid.feed([0x90,60,80],100);
   expect(()=>invalid.feed([60,0],90),throwsStateError);
 });
}
