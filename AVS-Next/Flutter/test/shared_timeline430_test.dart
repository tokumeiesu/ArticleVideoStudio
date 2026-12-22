import 'package:flutter_test/flutter_test.dart';
import '../lib/workspace_profile.dart';
import '../lib/timeline_gesture.dart';
import '../lib/timeline_media430.dart';
void main(){
 test('compact timeline settings round trip and old layout compatibility',(){
  const normal=TimelineViewSettings();expect(TimelineViewSettings.parse(normal.toJson()).compact,false);
  final compact=normal.copyWith(compact:true);expect(TimelineViewSettings.parse(compact.toJson()).compact,true);
  expect(TimelineGesture.compactLaneHeight,24.0);
 });
 test('compact drag uses actual row pitch',(){final g=TimelineGesture(id:'clip',ids:['clip'],revision:1,start:0,duration:1000,ticksPerPixel:1,trim:false,minLaneDelta:-3,maxLaneDelta:3,rowHeight:24);g.verticalPixels=24;expect(g.laneDelta,1);});
 test('old clips retain default media settings',(){expect(clipMedia({'legacy':null}),isEmpty);expect(clipMedia({'legacy':{'media430':{'fade_in':200}}})['fade_in'],200);});
}
