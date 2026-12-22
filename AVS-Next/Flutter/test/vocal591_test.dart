import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import '../lib/aivis_hub591.dart';
import '../lib/daw_runtime.dart';

void main(){
 test('Hub catalogue normalizes UUIDs and rejects duplicate / invalid rows',(){
  const id='a59cb814-0083-4369-8542-f51a29e72af7';
  final out=parseAivisHub591(jsonEncode({'results':[{'model_uuid':id.toUpperCase(),'name':' 音源 ','license':{'type':'terms'}},{'id':id,'name':'duplicate'},{'id':'../bad','name':'bad'}]}));
  expect(out,[{'id':id,'name':'音源','license':'terms','description':''}]);
  expect(()=>parseAivisHub591('{}'),throwsFormatException);
 });
 test('OpenUtau preferences must still exist in the admitted registry',(){
  final r=<String,dynamic>{'singers':[{'id':'a','name':'重音テト 通常'},{'id':'b','name':'重音テト 囁き'}],'phonemizers':['OpenUtau.Plugin.Builtin.JapaneseVCVPhonemizer','OpenUtau.Plugin.Builtin.JapaneseCVPhonemizer','OpenUtau.Plugin.Builtin.GermanDiphonePhonemizer']};
  expect(tetoConfig585(r)['singer'],'a');
  expect(tetoConfig585(r,preference:{'singer':'b','phonemizer':'OpenUtau.Plugin.Builtin.JapaneseCVPhonemizer'})['singer'],'b');
  expect(tetoConfig585(r,preference:{'singer':'bad','phonemizer':'OpenUtau.Plugin.Builtin.GermanDiphonePhonemizer'})['phonemizer'],'OpenUtau.Plugin.Builtin.JapaneseVCVPhonemizer');
 });
}
