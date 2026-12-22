import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/video_agent435.dart';

void main(){
 final clips=[{'id':'clip-a'},{'id':'clip-b'}];
 const receipt="```json\n{\n  \"summary\": \"Copy\",\n  \"steps\": [\n    {\n      \"target\": \"clip-a\",\n      \"action\": \"paste_excerpt\",\n      \"parameters\": {\n        \"from_seconds\": 1,\n        \"to_seconds\": 3,\n        \"start_seconds\": 8,\n        \"lane_id\": \"lane-b\"\n      }\n    },\n    {\n      \"target\": \"clip-b\",\n      \"action\": \"paste_excerpt\",\n      \"parameters\": {\n        \"from_seconds\": 0,\n        \"to_seconds\": 2,\n        \"start_seconds\": 10,\n        \"lane_id\": \"lane-b\"\n      }\n    }\n  ]\n}\n```";
 test('validated actual RTX reply retains both exact excerpts and positions',(){
  final plan=parseVideoAgent436(receipt,clips,3,0,1000,laneIds:{'lane-b'});
  expect(plan.command['steps'],[
   {'action':'paste_excerpt','id':'clip-a','start':8000,'lane':'lane-b','from':1000,'to':3000},
   {'action':'paste_excerpt','id':'clip-b','start':10000,'lane':'lane-b','from':0,'to':2000},
  ]);
  expect(()=>parseVideoAgent436(receipt,clips,3,0,1000,laneIds:{'lane-other'}),throwsFormatException);
  expect(()=>parseVideoAgent436(receipt,[clips.first],3,0,1000,laneIds:{'lane-b'}),throwsFormatException);
 });
 test('copy only instructions are distinguished from mixed moves',(){
  expect(copyOnlyTimeline924('2素材の区間をコピーしてください'),true);
  expect(copyOnlyTimeline924('移動してからコピーしてください'),false);
 });
}
