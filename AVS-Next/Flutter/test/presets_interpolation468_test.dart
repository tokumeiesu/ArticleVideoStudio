import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:avs_next/workflow_presets468.dart';
import 'package:avs_next/video_interpolation468.dart';
void main(){
 test('preset stores unknown audio graph as inert data and restores config',()async{
  final root=await Directory.systemTemp.createTemp('avs-preset468-');
  try{
   final store=WorkflowPresetStore468(root);
   const graph='{"a":{"class_type":"ExampleAudioNode","inputs":{"lyrics":"test"}},"b":{"class_type":"SaveAudio","inputs":{"audio":["a",0]}}}';
   final value=WorkflowPreset468('song','ACE-Step 1.5',graph,'','torch',512,512,'a','test');
   await store.save(value);await store.save(value);
   final rows=await store.list();expect(rows.length,2);expect(rows.first.$2.toJson(),value.toJson());
   await store.remove(rows.first.$1);expect((await store.list()).length,1);
   expect(()=>WorkflowPreset468.parse({...value.toJson(),'mode':'unknown'}),throwsFormatException);
   expect(()=>WorkflowPreset468.parse({...value.toJson(),'graph':'{}'}),throwsFormatException);
  }finally{await root.delete(recursive:true);}
 });
 test('offline interpolation keeps target and duration explicit',(){
  final args=interpolationArgs468('source.mkv','output.mkv',60,1.2);
  expect(args,contains('-n'));expect(args.join(' '),contains('minterpolate=fps=60:mi_mode=mci'));expect(args[args.indexOf('-t')+1],'1.200000');expect(()=>interpolationArgs468('a','b',17,1),throwsFormatException);
 });
}
