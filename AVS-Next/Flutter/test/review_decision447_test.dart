import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/review_decision447.dart';
import 'package:avs_next/video_agent435.dart';
void main(){
 test('review decisions are strict and only one revision allowed',(){
  for(final d in ['keep','stop']){
   final raw=jsonEncode({'decision':d,'reason':'理由','plan':null});
   expect(parseReviewDecision447(raw,allowRevision:false).decision,d);
  }
  for(final raw in ['{}','{"decision":"keep","reason":"","plan":null}','{"decision":"keep","reason":"x","plan":{}}','{"decision":"revise","reason":"x","plan":null}','{"decision":"stop","reason":"x","plan":null,"extra":true}']){
   expect(()=>parseReviewDecision447(raw,allowRevision:true),throwsFormatException);
  }
  final raw=jsonEncode({'decision':'revise','reason':'修正','plan':{'summary':'再計画','steps':[{'target':'v','action':'move','parameters':{'start_seconds':2}}]}});
  final d=parseReviewDecision447(raw,allowRevision:true);
  final plan=parseVideoAgent436(jsonEncode(d.replacement),[{'id':'v'}],5,0,1000);
  expect(plan.command['steps'][0]['start'],2000);
  expect(()=>parseReviewDecision447(raw,allowRevision:false),throwsFormatException);
  expect(()=>parseVideoAgent436(jsonEncode(d.replacement),[{'id':'other'}],5,0,1000),throwsFormatException);
 });
}
