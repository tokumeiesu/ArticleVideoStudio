
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/caption_interchange942.dart';
import 'package:avs_next/nomad_iconography896.dart';
import 'package:avs_next/subtitles436.dart';

void main(){
 test('drag travels through both poles and past two turns without a clamp',(){
  var pitch=0.0,yaw=0.0;
  final positions=<double>[];
  for(var i=0;i<12;i++){(pitch,yaw)=nomadOrbit942(pitch,yaw,const Offset(73,-73));positions.add(pitch);}
  expect(positions.any((p)=>p>90),isTrue);
  expect(positions.any((p)=>p< -90),isTrue);
  expect(pitch,closeTo(nomadWrap942(12*73*1.15),.00001));
  expect(yaw,closeTo(pitch,.00001));
  expect(nomadFlip940(-180,0,true),(0.0,0.0));
  expect(nomadFlip940(-180,0,false),isNull);
 });
 test('SRT and basic WebVTT preserve millisecond cue times and Unicode',(){
  final cues=parseCaptions942('1\r\n00:00:01,003 --> 00:00:02,450\r\nこんにちは\r\n世界\r\n\r\n2\r\n00:00:03,000 --> 00:00:05,000\r\n字幕',vtt:false);
  expect(cues.first.start,1003);expect(cues.first.text,'こんにちは\n世界');
  expect(parseCaptions942(subtitleFile942(cues,vtt:false),vtt:false),cues);
  expect(parseCaptions942(subtitleFile942(cues,vtt:true),vtt:true),cues);
  expect(()=>parseCaptions942('WEBVTT\n\n00:00:01.000 --> 00:00:02.000 line:10%\nx',vtt:true),throwsFormatException);
 });
 test('FilmCraft-style layout keeps controls in the embedded clip recipe',(){
  final style=SubtitleStyle827.extended942('Top',Colors.white,Colors.transparent,2,6,4,true,null,
    size:56,align:2,anchor:0,margin:33,spacing:170,strokeColor:Colors.green);
  final next=SubtitleStyle827.restore(style.name);
  expect(next.name,style.name);expect(next.align,2);expect(next.anchor,0);
  expect(next.size,56);expect(next.margin,33);expect(next.spacing,170);expect(next.strokeColor.toARGB32(),Colors.green.toARGB32());
  expect(SubtitleStyle827.restore('c941_ffffffff_0_0_5_1_1_0_0').stroke,1);
 });
}
