import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/daw_live_plugin.dart';

void main(){
  test('exact legacy note packet, ordering and bounds',(){
    final p=dawLiveNotePacket([const DawMidiEvent(0,60,100,17),const DawMidiEvent(1,67,0,255)]);
    expect(p,Uint8List.fromList([2,0,0,0,0,60,100,17,1,67,0,255]));
    expect(()=>dawLiveNotePacket([const DawMidiEvent(0,60,100,256)]),throwsFormatException);
    expect(()=>dawLiveNotePacket([const DawMidiEvent(0,60,100,1),const DawMidiEvent(0,60,0,0)]),throwsFormatException);
  });
  test('sample timing across blocks and note off before reattack',(){
    final p=DawInstrumentPlan.fromJson({'frames':770,'notes':[[30,300,0,60,127],[200,501,0,67,127],[300,512,0,60,100]]});
    List<List<int>> events(int f)=>p.nextBlock(f).map((e)=>[e.offset,e.channel,e.key,e.velocity]).toList();
    expect(events(0),[[30,0,60,127],[200,0,67,127]]);
    expect(events(256),[[44,0,60,0],[44,0,60,100],[245,0,67,0]]);
    expect(events(512),[[0,0,60,0]]);expect(events(768),isEmpty);
    expect(()=>events(768),throwsStateError);
  });
  test('invalid notes or same channel/key overlap are rejected',(){
    expect(()=>DawInstrumentPlan.fromJson({'frames':770,'notes':[[30,300,0,60,127],[200,501,0,60,127]]}),throwsFormatException);
    expect(()=>DawInstrumentPlan.fromJson({'frames':770,'notes':[[30,771,0,60,127]]}),throwsFormatException);
  });
}
