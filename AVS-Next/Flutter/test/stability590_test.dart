import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/core.dart';
import 'package:avs_next/midi_docks.dart';
import 'package:avs_next/wide_dock_toolbar.dart';
Json note(int start,int length,{int track=0,int channel=0,String lyric='あ'})=>{'start':start,'length':length,'track':track,'channel':channel,'lyric':lyric};
void main(){
 test('preview uses shared wide-dock layout',(){expect(isWideDock('プレイビュー'),isTrue);});
 test('lyric conflict is rejected before SMF publication',(){
  expect(midiConflict590([note(0,480),note(0,240,channel:1)],singing:true),isNotNull);
  expect(midiConflict590([note(0,480),note(480,480)],singing:true),isNull);
  expect(midiConflict590([note(0,480),note(240,480)],singing:true),isNotNull);
  expect(midiConflict590([note(0,480,lyric:''),note(0,240,lyric:'')],singing:false),isNull);
  expect(midiConflict590([note(0,480),note(0,480,track:1)],singing:true),isNull);
 });
}
