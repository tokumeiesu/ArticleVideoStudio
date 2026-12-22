import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/midi_docks.dart';
import 'package:avs_next/dock_registry.dart';
void main(){
 final score=<String,dynamic>{'ppq':480,'tempos':[{'tick':0,'us':500000},{'tick':480,'us':1000000}],'notes':[{'id':1,'track':0,'channel':0,'pitch':60,'velocity':100,'start':480,'length':480,'lyric':'あ'}]};
 test('source tempo maps both ways',(){final c=MidiClock.fromScore(score);expect(c.seconds(960),1.5);expect(c.tickAt(1.5),960);expect(midiSnap(181,480),240);});
 test('source phase respects clip trim and repeat',(){final t=MidiTarget({'start':1000,'duration':500,'source_in':500},{},score);expect(midiSourceTick(t,1000,1000),480);expect(midiSourceTick(t,1500,1000,repeat:true,effectiveEnd:3000),480);expect(midiSourceTick(t,999,1000),-1);});
 test('UST preserves source duration with leading rest',(){final text=buildUst(score,0,0);expect(text,contains('Length=480\nLyric=R'));expect(text,contains('Length=960\nLyric=あ'));expect(()=>buildUst(score,0,1),throwsFormatException);});
 test('DAW docks are global modules',(){for(final n in ['ピアノロール・歌唱','楽器・音源ブラウザー']){expect(dockRegistration(n,[])?.role,DockRole.module);expect(primaryDockCatalog([]),contains(n));}});
}
