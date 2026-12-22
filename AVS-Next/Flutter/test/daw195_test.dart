import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/daw_chord_track.dart';
import 'package:avs_next/daw_instruments.dart';
void main(){
 test('legacy drum map includes 16 pads, MIDI note names stable',(){expect(drumPads.length,16);expect(drumNote(36),'C2');expect(drumPads[42],'Closed HH');expect(dawSettings({})['gain'],1.0);});
 test('chord regions use source time and clip range',(){final p=<String,dynamic>{'tick_rate':1000,'assets':[{'id':'a','kind':'midi','legacy':{'midi_daw_settings':{'chord_track':true},'midi_score':{'ppq':480,'tempos':[{'tick':0,'us':500000}],'notes':[for(final n in [60,64,67]){'pitch':n,'channel':0,'start':0,'length':480}]}}}],'nodes':[{'asset':'a','parent':null,'start':1000,'duration':1000,'source_in':250}]};final c=chordRegions(p,null);expect(c.single.label,'C');expect(c.single.start,1.0);expect(c.single.end,1.25);expect(chordLabel([57,60,64]),'Am');});
}
